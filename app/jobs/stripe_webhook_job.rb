# frozen_string_literal: true

class StripeWebhookJob < ApplicationJob
  queue_as :critical

  HANDLED_EVENTS = %w[
    checkout.session.completed
    customer.subscription.updated
    customer.subscription.deleted
    invoice.payment_failed
  ].freeze

  def perform(event_json)
    event = Stripe::Event.construct_from(JSON.parse(event_json, symbolize_names: true))
    return unless HANDLED_EVENTS.include?(event.type)

    Billing::SubscriptionHandlerService.call(event)
  end
end
