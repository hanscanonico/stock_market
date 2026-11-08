# frozen_string_literal: true

module Assets
  # Once per asset so run tallies stay exact.
  class RecordSyncSuccessService
    include Callable
    include SyncTelemetry

    def initialize(asset, attempt_number: 1, run_id: nil, price_source: nil)
      @asset = asset
      @attempt_number = attempt_number
      @run_id = run_id
      @price_source = price_source
    end

    def call
      best_effort(@asset.symbol) do
        AssetSyncAttempt.create!(
          asset_sync_run_id: @run_id, asset: @asset, symbol: @asset.symbol, category: @asset.category,
          status: "succeeded", attempt_number: @attempt_number, data_through: @asset.asset_values.maximum(:date),
          price_source: @price_source
        )
        AssetSyncRun.find(@run_id).record_outcome!(succeeded: true) if @run_id
      end
      # An outbox write rather than a direct enqueue, so the indicator-snapshot
      # rebuild signal survives a down consumer.
      best_effort(@asset.symbol) { OutboxEvent.record_asset_data_updated!(@asset) }
    end
  end
end
