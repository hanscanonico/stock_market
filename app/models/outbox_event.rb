# frozen_string_literal: true

# Transactional-outbox row. Producers write one of these in the same transaction
# as the state change it describes; a consumer (Outbox::ProcessEventsJob) later
# reacts and stamps processed_at. Durable and replayable: the signal survives a
# crash between the state change and any downstream reaction.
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
