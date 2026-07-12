# frozen_string_literal: true

class CreateIndicatorSnapshotsAndOutbox < ActiveRecord::Migration[8.1]
  def change
    # Transactional outbox: a durable "this changed" event written in the same
    # breath as the state change, so a downstream projection or notification is
    # never lost to a crash between the write and the enqueue.
    create_table :outbox_events do |t|
      t.string :event_type, null: false
      t.string :aggregate_type, null: false
      t.bigint :aggregate_id, null: false
      t.jsonb :payload, null: false, default: {}
      t.datetime :processed_at

      t.timestamps
    end
    # Partial index: the consumer only ever scans the unprocessed tail.
    add_index :outbox_events, :created_at, where: "processed_at IS NULL",
                                           name: "index_outbox_events_unprocessed"
    add_index :outbox_events, %i[aggregate_type aggregate_id]

    # Derived projection of a single indicator's value for an asset on a date.
    # A replaceable fact, rebuilt from the immutable OHLCV rows — never a source
    # of truth. spec_key uniquely identifies the (kind, period, params, output)
    # tuple so it survives nullable periods without NULL-distinctness surprises.
    create_table :indicator_snapshots do |t|
      t.references :asset, null: false, foreign_key: true
      t.date :date, null: false
      t.string :kind, null: false
      t.integer :period
      t.string :params_digest, null: false, default: ""
      t.string :output, null: false
      t.string :spec_key, null: false
      t.decimal :value, precision: 20, scale: 8

      t.timestamps
    end
    add_index :indicator_snapshots, %i[asset_id date spec_key], unique: true,
                                                                name: "index_indicator_snapshots_uniqueness"
    add_index :indicator_snapshots, %i[asset_id spec_key date]
  end
end
