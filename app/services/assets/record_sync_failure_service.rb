# frozen_string_literal: true

module Assets
  # Once per asset, on final failure only, so run tallies stay exact.
  class RecordSyncFailureService
    include Callable
    include SyncTelemetry

    def initialize(symbol, category, error, attempt_number: 1, run_id: nil, price_source: nil)
      @symbol = symbol
      @category = category
      @error = error
      @attempt_number = attempt_number
      @run_id = run_id
      @price_source = price_source
    end

    def call
      best_effort(@symbol) do
        AssetSyncAttempt.create!(
          asset_sync_run_id: @run_id, asset: Asset.find_by_symbol(@symbol), symbol: @symbol, category: @category,
          status: "failed", attempt_number: @attempt_number, price_source: @price_source,
          error_class: @error.class.name, error_message: @error.message.to_s.truncate(1000)
        )
        AssetSyncRun.find(@run_id).record_outcome!(succeeded: false) if @run_id
      end
    end
  end
end
