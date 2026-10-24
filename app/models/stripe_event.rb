# frozen_string_literal: true

# Inbox ledger, not an applied-events log: unhandled and stale events are ledgered too (docs/adr/0004).
class StripeEvent < ApplicationRecord
  # Must run inside the transaction that applies the event. ON CONFLICT DO NOTHING so racing
  # deliveries resolve in Postgres. Nil means already resolved.
  def self.claim(event)
    now = Time.current

    insert_all(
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
