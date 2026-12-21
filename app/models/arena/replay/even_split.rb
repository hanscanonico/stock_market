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
        @value = stake.to_f
        @shares = {}
        @prices = {}
        @points = []
      end

      delegate :size, to: :@shares

      # Once a week is enough for a line on a chart, and pricing the whole list every day would double a run's time.
      def visit(day)
        return unless @points.empty? || day.cweek != @points.last.first.cweek || day == @market.trading_days.last

        @prices.merge!(usd_closes(@shares.keys, day))
        @value = @shares.sum { |asset, shares| shares * @prices.fetch(asset) } if @shares.any?
        split(day) if @points.empty? || day.year != @points.last.first.year
        @points << [day, @value]
      end

      private

      def split(day)
        @prices = usd_closes(@market.universe(@agent, on: day), day)
        @shares = @prices.transform_values { |price| @value / @prices.size / price }
      end

      def usd_closes(assets, day)
        quotes = Quotes.new(market: @market, on: day).for(assets)
        assets.index_with { |asset| quotes.fetch(asset.id).usd_close&.to_f }.compact
      end
    end
  end
end
