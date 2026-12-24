# frozen_string_literal: true

module Arena
  # Buy-and-hold of a reference asset in USD: no fees, the last close carried over days without a bar.
  # See docs/adr/0019-arena-benchmark.md.
  class Benchmark
    SYMBOL = "SPY"
    BY_CATEGORY = { "commodity" => "GC=F", "crypto" => "BTC-USD" }.freeze
    CARRY_DAYS = 14 # spans any market holiday; an older close is no price for the day

    # A strategy on a single asset is measured against holding that asset.
    def self.symbol_for(agent)
      symbols = agent.universe_symbols
      return symbols.first if symbols.one?

      BY_CATEGORY.fetch(agent.universe_category || shared_category(symbols), SYMBOL)
    end

    def self.shared_category(symbols)
      categories = Asset.where(symbol: symbols).map(&:category).uniq
      categories.first if categories.one?
    end
    private_class_method :shared_category

    # What +stake+ became on each day, or nothing when a day has no price.
    def self.series(dates, symbol: SYMBOL, stake: Backtest::STAKE)
      return [] if dates.empty?

      new(symbol: symbol, from: dates.first, to: dates.last).series(dates, stake: stake)
    end

    # The same beside a live agent, over the closes that its runs traded at.
    def self.live_series(dates)
      dates.zip(series(dates.map { |date| PricedDay.for(date) }).map(&:last)).select(&:last)
    end

    def initialize(from:, to:, symbol: SYMBOL)
      bars = Assets::Value.joins(:asset).where(assets: { symbol: symbol }, date: (from - CARRY_DAYS)..to)
                          .where("close > 0").order(:date).pluck(:date, :close, "assets.currency")
      @closes = in_usd(bars, currency: bars.first&.last.presence || "USD", to: to)
    end

    def return_pct(from:, to:)
      entry = close_on(from)
      exit = close_on(to)
      Backtest.return_pct(exit, entry) if entry && exit
    end

    def live_return_pct(from:, to:) = return_pct(from: PricedDay.for(from), to: PricedDay.for(to))

    # Up to a price of the moment.
    def return_to(price, from:)
      entry = close_on(PricedDay.for(from))
      Backtest.return_pct(price, entry) if entry && price
    end

    def series(dates, stake:)
      closes = dates.map { |date| close_on(date) }
      return [] if closes.any?(&:nil?)

      dates.zip(closes).map { |date, close| [date, stake * close / closes.first] }
    end

    private

    def in_usd(bars, currency:, to:)
      return bars.map { |date, close, _currency| [date, close] } if currency == "USD"

      fx = Replay::FxRates.new([currency], ends_on: to)
      bars.filter_map do |date, close, _currency|
        rate = fx.rates([currency], on: date)[currency]
        [date, close * rate.to_d] if rate
      end
    end

    def close_on(date)
      index = @closes.bsearch_index { |bar_date, _close| bar_date > date } || @closes.size
      return if index.zero?

      bar_date, close = @closes[index - 1]
      close if bar_date >= date - CARRY_DAYS
    end
  end
end
