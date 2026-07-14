# frozen_string_literal: true

# Inbox ledger of Stripe webhook deliveries: one row per event Stripe sent us
# that we have already applied.
class StripeEvent < ApplicationRecord
  # Claims an event for processing, returning nil when it has been applied
  # before so at-least-once delivery collapses into exactly-once handling.
  #
  # Must run inside the transaction that applies the event: the claim and the
  # state change have to commit or roll back together, otherwise a handler that
  # crashes half-way would leave the event claimed but never applied.
  #
  # ON CONFLICT DO NOTHING rather than an exists? check, so two deliveries
  # racing each other resolve in Postgres instead of both passing the check.
  def self.claim(event)
    now = Time.current

    insert_all( # rubocop:disable Rails/SkipsModelValidations
      [{
        stripe_event_id: event.id,
        event_type: event.type,
        event_created_at: Time.zone.at(event.created),
        created_at: now,
        updated_at: now
      }],
      unique_by: :stripe_event_id,
      returning: :id
    ).rows.dig(0, 0)
  end
end
