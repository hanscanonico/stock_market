# frozen_string_literal: true

# Applies one Stripe webhook delivery. This job — not the HTTP request — is the
# durable boundary: StripeWebhooksController acks with `head :ok` as soon as the
# job is enqueued, so Stripe will never redeliver. Any retry has to come from
# here.
class StripeWebhookJob < ApplicationJob
  queue_as :critical

  HANDLED_EVENTS = %w[
    checkout.session.completed
    customer.subscription.updated
    customer.subscription.deleted
    invoice.payment_failed
  ].freeze

  # Infrastructure failures only, never application errors: a RecordInvalid or a
  # real SQL error is a bug and must stay visible in failed executions rather
  # than being retried into silence. Safe to retry because the ledger claim rolls
  # back with the transaction, so the next attempt re-claims and re-applies.
  # ActiveRecord::Deadlocked is already covered by ApplicationJob.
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
