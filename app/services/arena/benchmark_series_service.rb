# frozen_string_literal: true

module Arena
  # Buy-and-hold of the strategy's reference asset over a backtest's days: the stake bought at the first day's
  # close, no fees, the last close carried over days without a bar. Empty when the asset has no price that day.
  class BenchmarkSeriesService
    include Callable

    DEFAULT_SYMBOL = "SPY"

    def self.symbol_for(agent)
      StrategyRegistry.fetch(agent.strategy_key).benchmark_symbol || DEFAULT_SYMBOL
    end

    def initialize(symbol:, dates:)
      @symbol = symbol
      @dates = dates
    end

    def call
      asset = Asset.find_by(symbol: @symbol)
      return [] if asset.nil? || @dates.empty?

      closes = asset.asset_values.on_or_before(@dates.last).where("close > 0").order(:date).pluck(:date, :close)
      entry = close_on(closes, @dates.first)
      return [] if entry.nil?

      @dates.map { |date| [date, Backtest::STAKE * close_on(closes, date) / entry] }
    end

    private

    def close_on(closes, date)
      index = closes.bsearch_index { |bar_date, _close| bar_date > date } || closes.size
      closes[index - 1]&.last if index.positive?
    end
  end
end
