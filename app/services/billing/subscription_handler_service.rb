# frozen_string_literal: true

module Billing
  class SubscriptionHandlerService
    def self.call(event)
      new(event).call
    end

    def initialize(event)
      @event = event
    end

    def call
      case @event.type
      when "checkout.session.completed"
        handle_checkout_completed
      when "customer.subscription.updated"
        handle_subscription_updated
      when "customer.subscription.deleted"
        handle_subscription_deleted
      when "invoice.payment_failed"
        handle_payment_failed
      end
    end

    private

    def handle_checkout_completed
      session = @event.data.object
      user = User.find_by(id: session.client_reference_id)
      return unless user

      user.with_lock do
        user.update!(
          stripe_customer_id: session.customer,
          stripe_subscription_id: session.subscription,
          subscription_status: "active"
        )
        user.sync_plan_from_stripe!
      end
    end

    def handle_subscription_updated
      subscription = @event.data.object
      user = User.find_by(stripe_subscription_id: subscription.id)
      return unless user

      user.with_lock do
        return if user.subscription_status == subscription.status

        user.update!(subscription_status: subscription.status)
        user.sync_plan_from_stripe!
      end
    end

    def handle_subscription_deleted
      subscription = @event.data.object
      user = User.find_by(stripe_subscription_id: subscription.id)
      return unless user

      user.with_lock do
        user.cancel_stripe_data!
      end
    end

    def handle_payment_failed
      invoice = @event.data.object
      user = User.find_by(stripe_customer_id: invoice.customer)
      return unless user

      user.with_lock do
        user.update!(subscription_status: "past_due")
        user.sync_plan_from_stripe!
      end
    end
  end
end
