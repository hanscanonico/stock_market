# frozen_string_literal: true

module Arena
  module Strategies
    # Pure: { asset => ascending Assets::Value rows } and an as-of date in, a best-first
    # [{ asset:, score: }] ranking out. The engine applies top_n.
    class Base
      def initialize(config:, agent: nil)
        @config = config
        @agent = agent
      end

      def top_n
        @config.fetch(:top_n)
      end

      # Best first; the engine buys the first top_n and sells what falls out.
      def rank(universe, market:, on:, **)
        score(market.windows(universe, on: on, rows: window_rows), on).pluck(:asset)
      end

      # Whether it sets the size of each holding itself, with #targets, on the days that are #due?. The engine ranks for
      # the others, and sells their holdings whole.
      def scheduled? = false

      # What the earliest start of a test waits for in an asset: bars, with some to spare, and months since the first.
      def bars_needed = window_rows
      def months_needed = 0

      # Those of +assets+, which all have a price, that it knows enough about to choose from that day.
      def choosable(assets, **) = assets

      # Those that can fill one of its places by themselves: what it falls back on takes that of an asset it chose.
      def rankable(assets, **) = choosable(assets, **)

      # Whether an agent without a round can open one that day.
      def ready_on?(_date) = true

      # Whether its picks of the day were made after that close, which it then can't buy at.
      def decided_after?(_close_date, **) = false

      # Whether a holding has moved so far from the price paid, or from its peak, that it is sold whatever its rank.
      def limit_reached?(**) = false

      # Whether it needs each holding's peak to tell.
      def trails? = false

      # Which of the assets sold at a limit may not be bought back yet.
      def resting_ids(_asset_ids, _universe, **) = []

      # Instruments it reads without trading them, whose bars a replay loads too.
      def watched_symbols = []

      # What a replay loads of each bar besides its date.
      def bar_columns
        %i[close volume]
      end

      # How many equal parts the free cash is cut into, one per buy.
      def cash_parts(buys:, **)
        buys
      end

      # Trailing rows per asset that #score reads; fewer than the full window only where the ranking cannot change.
      def window_rows
        RecentWindowService::DEFAULT_ROWS
      end

      def score(_values_by_asset, _as_of)
        raise NotImplementedError
      end
    end
  end
end
