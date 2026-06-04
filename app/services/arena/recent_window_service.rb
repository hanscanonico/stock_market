# frozen_string_literal: true

module Arena
  # Loads the recent price window (ascending) ending at/before +as_of+ for each
  # asset, sized to cover the heaviest indicator's warmup. One bounded query per
  # asset, mirroring EvaluateIndicatorAlertsJob's windowed +.last(N)+ loading.
  class RecentWindowService
    include Callable

    DEFAULT_ROWS = 250

    def initialize(assets:, as_of:, rows: DEFAULT_ROWS)
      @assets = assets
      @as_of = as_of
      @rows = rows
    end

    def call
      @assets.index_with do |asset|
        Assets::Value.where(asset_id: asset.id, date: ..@as_of).order(date: :asc).last(@rows)
      end
    end
  end
end
