# frozen_string_literal: true

# The durable boundary: the controller acks once this is enqueued, so Stripe never redelivers and any
# retry must come from here.
class StripeWebhookJob < ApplicationJob
  queue_as :critical

  HANDLED_EVENTS = %w[
    checkout.session.completed
    customer.subscription.updated
    customer.subscription.deleted
    invoice.payment_failed
  ].freeze

  # Infrastructure only: application errors are bugs and must stay visible. Safe because the ledger claim
  # rolls back with the transaction. Deadlocked is already retried by ApplicationJob.
  RETRYABLE_INFRASTRUCTURE_ERRORS = [
    ActiveRecord::ConnectionNotEstablished,
    ActiveRecord::ConnectionFailed,
    ActiveRecord::LockWaitTimeout,
    ActiveRecord::SerializationFailure
  ].freeze
  MAX_ATTEMPTS = 5

  retry_on(*RETRYABLE_INFRASTRUCTURE_ERRORS, wait: :polynomially_longer, attempts: MAX_ATTEMPTS)

  def perform(event_json)
    event = Stripe::Event.construct_from(JSON.parse(event_json, symbolize_names: true))
    return unless HANDLED_EVENTS.include?(event.type)

    Billing::SubscriptionHandlerService.call(event)
  end
end
