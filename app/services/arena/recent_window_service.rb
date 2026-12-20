# frozen_string_literal: true

module Arena
  # Each asset's trailing rows, oldest first, none dated after as_of: the no-lookahead boundary of ADR 0005.
  class RecentWindowService
    include Callable

    # Sized for the heaviest indicator's warmup the strategies use.
    DEFAULT_ROWS = 250

    def initialize(assets:, as_of:, rows: DEFAULT_ROWS)
      @assets = assets
      @as_of = as_of
      @rows = rows
    end

    def call
      windows = Assets::Value.trailing_by_asset(@assets.map(&:id), @rows, as_of: @as_of)
      @assets.index_with { |asset| windows.fetch(asset.id, []) }
    end
  end
end
