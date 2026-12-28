# frozen_string_literal: true

module Arena
  module Replay
    # When the strategy could first buy each asset of the user's list: at first, some have too few past prices.
    class LateAssets
      def initialize(agent:, market:)
        @agent = agent
        @market = market
        @first_day = market.trading_days.first
        @days = agent.universe_symbols.index_with(nil)
      end

      def visit(day)
        waited_for = @days.select { |_symbol, since| since.nil? }
        return if waited_for.empty?

        assets = @market.universe(@agent, on: day).select { |asset| waited_for.key?(asset.symbol) }
        assets = priced_on(day, assets) unless day == @first_day # which trades at the last close
        @agent.strategy.choosable(assets, market: @market, on: day).each { |asset| @days[asset.symbol] = day }
      end

      # [[symbol, that day]] for those that weren't there on the first one, the day nil if it never came.
      def to_a
        late = @days.reject { |_symbol, since| since == @first_day }
        late.sort_by { |symbol, since| [since ? 0 : 1, since, symbol] }
      end

      # The first day on which it could fill its places, or hold its whole list. Nil if it never could, or has no list.
      def enough_on
        listed = @days.values_at(*@agent.listed_symbols)
        listed.compact.sort[[@agent.strategy.top_n, listed.size].min - 1]
      end

      private

      def priced_on(day, assets)
        @market.windows(assets, on: day, rows: 1).select { |_asset, (bar)| bar.date == day }.keys
      end
    end
  end
end
