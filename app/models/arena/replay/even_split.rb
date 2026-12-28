# frozen_string_literal: true

module Arena
  module Replay
    # The stake split equally over every asset the strategy could buy, again each year, at no cost. It has the
    # strategy's own hindsight: both know only assets that survived to today (docs/adr/0020-arena-rules.md).
    class EvenSplit
      attr_reader :points

      def initialize(market:, agent:, stake: Backtest::STAKE)
        @market = market
        @agent = agent
        @daily = agent.universe_symbols.any?
        @value = stake.to_f
        @shares = {}
        @prices = {}
        @points = []
      end

      delegate :size, to: :@shares

      def visit(day)
        return unless due?(day)

        @prices.merge!(usd_closes(@shares.keys, day))
        @value = @shares.sum { |asset, shares| shares * @prices.fetch(asset) } if @shares.any?
        split(day) if @points.empty? || day.year != @points.last.first.year
        @points << [day, @value]
      end

      private

      # A few chosen assets are priced every day, as the strategy is. That would double a run's time for a whole
      # category, where once a week is enough for a line on a chart.
      def due?(day)
        @daily || @points.empty? || day.cweek != @points.last.first.cweek || day == @market.trading_days.last
      end

      def split(day)
        @prices = usd_closes(@agent.choices(@market.universe(@agent, on: day)), day)
        @shares = @prices.transform_values { |price| @value / @prices.size / price }
      end

      def usd_closes(assets, day)
        quotes = @market.quotes(assets, on: day)
        assets.index_with { |asset| quotes.fetch(asset.id).usd_close&.to_f }.compact
      end
    end
  end
end
