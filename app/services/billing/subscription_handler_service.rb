# frozen_string_literal: true

module Billing
  # Ledger, watermark and user lookup by subscription (never customer) keep unordered redeliveries from
  # regressing entitlement. Read docs/adr/0004-stripe-webhook-ordering.md before touching a handler.
  class SubscriptionHandlerService
    def self.call(event)
      new(event).call
    end

    def initialize(event)
      @event = event
    end

    def call
      StripeEvent.transaction do
        apply if StripeEvent.claim(@event)
      end
      PlanMailer.payment_refused(@newly_refused).deliver_later if @newly_refused
    end

    private

    def apply
      case @event.type
      when "checkout.session.completed"    then handle_checkout_completed
      when "customer.subscription.updated" then handle_subscription_updated
      when "customer.subscription.deleted" then handle_subscription_deleted
      when "invoice.payment_failed"        then handle_payment_failed
      end
    end

    def handle_checkout_completed
      session = @event.data.object
      user = User.find_by(id: session.client_reference_id)
      return unless user

      apply_to(user) do
        user.update!(
          stripe_customer_id: stripe_id(session.customer),
          stripe_subscription_id: stripe_id(session.subscription),
          subscription_status: "active",
          subscription_cancel_at: nil
        )
        user.sync_plan_from_stripe!
        track_subscription_started(user, session)
      end
    end

    # `revenue` stays in Stripe's minor unit, the form PostHog revenue analytics reads.
    def track_subscription_started(user, session)
      properties = { revenue: session[:amount_total], currency: session[:currency]&.upcase,
                     subscription_id: stripe_id(session.subscription) }.compact
      Funnel::TrackService.call(user:, event: :subscription_started, properties:)
    end

    def handle_subscription_updated
      subscription = @event.data.object
      user = user_for_subscription(stripe_id(subscription))
      return unless user

      apply_to(user) do
        status_changed = user.subscription_status != subscription.status
        user.update!(subscription_status: subscription.status, subscription_cancel_at: cancel_at(subscription))
        user.sync_plan_from_stripe! if status_changed
      end
      # Stripe keeps the card that paid a renewal just after it sends this event.
      UseNewCardJob.set(wait: 1.minute).perform_later(user)
    end

    def handle_subscription_deleted
      subscription = @event.data.object
      user = user_for_subscription(stripe_id(subscription))
      return unless user

      apply_to(user) { user.cancel_stripe_data! }
    end

    def handle_payment_failed
      invoice = @event.data.object
      user = user_for_subscription(invoice_subscription_id(invoice))
      return unless user

      apply_to(user) do
        user.update!(subscription_status: "past_due")
        user.sync_plan_from_stripe!
      end
    end

    # A blank id must never reach `find_by`, which would match an arbitrary user
    # whose subscription id is NULL — that is every canceled account.
    def user_for_subscription(subscription_id)
      return if subscription_id.blank?

      User.find_by(stripe_subscription_id: subscription_id)
    end

    def apply_to(user)
      user.with_lock do
        next if superseded?(user)

        already_told = user.payment_refused?
        yield
        user.update!(stripe_event_at: event_time)
        @newly_refused = user if user.payment_refused? && !already_told
      end
    end

    # Stripe event timestamps have second granularity, so only a strictly older
    # event is refused: two events in the same second keep their delivery order.
    def superseded?(user)
      user.stripe_event_at.present? && event_time < user.stripe_event_at
    end

    def event_time
      @event_time ||= Time.zone.at(@event.created)
    end

    # Stripe fills cancel_at for portal cancellations and for cancel_at_period_end alike.
    def cancel_at(subscription)
      timestamp = subscription[:cancel_at]
      Time.zone.at(timestamp) if timestamp
    end

    # Stripe's Basil API (2025-03-31) moved the pointer under `parent`, and the account default decides
    # the shape. Nil is meaningful: a one-off invoice has no subscription.
    def invoice_subscription_id(invoice)
      direct = stripe_id(invoice[:subscription])
      return direct if direct

      details = invoice[:parent]&.[](:subscription_details)
      stripe_id(details&.[](:subscription))
    end

    # A Stripe id field arrives as a bare string unless the event expanded it
    # into the full object.
    def stripe_id(value)
      return value if value.is_a?(String)

      value.id if value.respond_to?(:id)
    end
  end
end
