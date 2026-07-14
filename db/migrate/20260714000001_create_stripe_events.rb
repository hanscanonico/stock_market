# frozen_string_literal: true

class CreateStripeEvents < ActiveRecord::Migration[8.1]
  def change
    # Inbox ledger for Stripe webhook deliveries. Stripe guarantees at-least-once
    # delivery, so a row here is what collapses a redelivery into a no-op. The
    # claim is written in the same transaction as the state change it authorizes,
    # so a handler that raises leaves no half-applied state and any later attempt
    # re-claims and re-applies cleanly.
    create_table :stripe_events do |t|
      t.string :stripe_event_id, null: false
      t.string :event_type, null: false
      t.datetime :event_created_at, null: false

      t.timestamps
    end
    add_index :stripe_events, :stripe_event_id, unique: true

    # Watermark: the `created` time of the newest Stripe event already applied to
    # this user. Stripe does not guarantee ordering, so this is what stops a
    # delayed event from reinstating state that a later one already superseded.
    add_column :users, :stripe_event_at, :datetime
  end
end
