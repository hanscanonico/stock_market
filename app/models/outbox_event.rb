# frozen_string_literal: true

# Written in the same transaction as the state change it describes; Outbox::ProcessEventsJob reacts later.
# See docs/adr/0002-indicator-projection.md.
class OutboxEvent < ApplicationRecord
  ASSET_DATA_UPDATED = "asset_data_updated"

  scope :unprocessed, -> { where(processed_at: nil).order(:created_at) }

  def self.record_asset_data_updated!(asset)
    create!(event_type: ASSET_DATA_UPDATED, aggregate_type: "Asset", aggregate_id: asset.id,
            payload: { symbol: asset.symbol })
  end

  def mark_processed!
    update!(processed_at: Time.current)
  end
end
