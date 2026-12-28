# frozen_string_literal: true

module Arena
  module Replay
    # When the strategy could first buy each asset of the user's list: at first, some have too few past prices.
    class LateAssets
      def initialize(agent:, market:)
        @agent = agent
        @market = market
        @first_day = market.trading_days.first
        @choosable = agent.universe_symbols.index_with(nil)
        @rankable = agent.listed_symbols.index_with(nil)
      end

      def visit(day)
        date(@choosable, day) { |assets| @agent.strategy.choosable(assets, market: @market, on: day) }
        date(@rankable, day) { |assets| @agent.strategy.rankable(assets, market: @market, on: day) }
      end

      # [[symbol, that day]] for those that weren't there on the first one, the day nil if it never came.
      def to_a
        late = @choosable.reject { |_symbol, since| since == @first_day }
        late.sort_by { |symbol, since| [since ? 0 : 1, since, symbol] }
      end

      # The first day on which it could fill its places, or hold its whole list. Nil if it never could, or has no list.
      def enough_on
        @rankable.values.compact.sort[[@agent.strategy.top_n, @rankable.size].min - 1]
      end

      private

      def date(days, day)
        waited_for = days.select { |_symbol, since| since.nil? }
        return if waited_for.empty?

        assets = @market.universe(@agent, on: day).select { |asset| waited_for.key?(asset.symbol) }
        assets = priced_on(day, assets) unless day == @first_day # which trades at the last close
        yield(assets).each { |asset| days[asset.symbol] = day }
      end

      def priced_on(day, assets)
        @market.windows(assets, on: day, rows: 1).select { |_asset, (bar)| bar.date == day }.keys
      end
    end
  end
end
