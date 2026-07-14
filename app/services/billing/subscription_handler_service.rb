# frozen_string_literal: true

module Billing
  # Applies Stripe subscription webhooks to the local entitlement state.
  #
  # Stripe delivers at-least-once and in no guaranteed order, so nothing here
  # trusts an event to be new or unique. Three rules keep local state from
  # regressing to a superseded one:
  #
  #   * the StripeEvent ledger collapses redeliveries of the same event id;
  #   * the per-user `stripe_event_at` watermark refuses events older than the
  #     newest one already applied;
  #   * every handler resolves its user through the subscription the event is
  #     about, never through the customer, which outlives the subscription.
  #
  # The ledger claim and the state change share one transaction, so a handler
  # that raises leaves no half-applied state: the claim rolls back with it and a
  # later attempt reprocesses the event cleanly. That later attempt can only come
  # from StripeWebhookJob's retry policy — Stripe itself will not redeliver,
  # since StripeWebhooksController acks the delivery as soon as the job is
  # enqueued.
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
          subscription_status: "active"
        )
        user.sync_plan_from_stripe!
      end
    end

    def handle_subscription_updated
      subscription = @event.data.object
      user = user_for_subscription(stripe_id(subscription))
      return unless user

      apply_to(user) do
        next if user.subscription_status == subscription.status

        user.update!(subscription_status: subscription.status)
        user.sync_plan_from_stripe!
      end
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

    # The user a subscription event is about. A blank id must never reach
    # `find_by`, which would match an arbitrary user whose subscription id is
    # NULL — that is every canceled account.
    def user_for_subscription(subscription_id)
      return if subscription_id.blank?

      User.find_by(stripe_subscription_id: subscription_id)
    end

    # Runs a transition under the user's row lock unless a newer Stripe event has
    # already been applied, then advances the watermark.
    def apply_to(user)
      user.with_lock do
        next if superseded?(user)

        yield
        user.update!(stripe_event_at: event_time)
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

    # Stripe's Basil API version (2025-03-31) moved the invoice's subscription
    # pointer from `invoice.subscription` to
    # `invoice.parent.subscription_details.subscription`. The account's default
    # API version decides which shape arrives here, so accept either. Nil is a
    # meaningful answer: a one-off invoice has no subscription to act on.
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
