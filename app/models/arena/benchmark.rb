# frozen_string_literal: true

module Arena
  # Buy-and-hold of a reference asset: no fees, the last close carried over days without a bar.
  # See docs/adr/0019-arena-benchmark.md.
  class Benchmark
    SYMBOL = "SPY"
    CARRY_DAYS = 14 # spans any market holiday; an older close is no price for the day

    def self.symbol_for(agent)
      StrategyRegistry.fetch(agent.strategy_key).benchmark_symbol || SYMBOL
    end

    # What +stake+ became on each day, or nothing when the first day has no price.
    def self.series(dates, symbol: SYMBOL, stake: Backtest::STAKE)
      return [] if dates.empty?

      new(symbol: symbol, from: dates.first, to: dates.last).series(dates, stake: stake)
    end

    def initialize(from:, to:, symbol: SYMBOL)
      @closes = Assets::Value.joins(:asset).where(assets: { symbol: symbol }, date: (from - CARRY_DAYS)..to)
                             .where("close > 0").order(:date).pluck(:date, :close)
    end

    def return_pct(from:, to:)
      entry = close_on(from)
      exit = close_on(to)
      Backtest.return_pct(exit, entry) if entry && exit
    end

    def series(dates, stake:)
      entry = close_on(dates.first)
      return [] if entry.nil?

      dates.map { |date| [date, stake * close_on(date) / entry] }
    end

    private

    def close_on(date)
      index = @closes.bsearch_index { |bar_date, _close| bar_date > date } || @closes.size
      @closes[index - 1].last if index.positive?
    end
  end
end
