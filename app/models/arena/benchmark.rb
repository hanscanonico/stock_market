# frozen_string_literal: true

module Arena
  # Buy-and-hold of a reference asset: no fees, the last close carried over days without a bar.
  # See docs/adr/0019-arena-benchmark.md.
  class Benchmark
    SYMBOL = "SPY"
    BY_CATEGORY = { "commodity" => "GC=F", "crypto" => "BTC-USD" }.freeze
    CARRY_DAYS = 14 # spans any market holiday; an older close is no price for the day

    def self.symbol_for(agent)
      BY_CATEGORY.fetch(agent.universe_category, SYMBOL)
    end

    # What +stake+ became on each day, or nothing when a day has no price.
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
      closes = dates.map { |date| close_on(date) }
      return [] if closes.any?(&:nil?)

      dates.zip(closes).map { |date, close| [date, stake * close / closes.first] }
    end

    private

    def close_on(date)
      index = @closes.bsearch_index { |bar_date, _close| bar_date > date } || @closes.size
      return if index.zero?

      bar_date, close = @closes[index - 1]
      close if bar_date >= date - CARRY_DAYS
    end
  end
end
