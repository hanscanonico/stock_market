# frozen_string_literal: true

module Arena
  # Sized for the heaviest indicator's warmup; mirrors EvaluateIndicatorAlertsJob's trailing loading.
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
        asset.asset_values.on_or_before(@as_of).trailing(@rows)
      end
    end
  end
end
