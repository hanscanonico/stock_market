# frozen_string_literal: true

module Arena
  # Buy-and-hold of a reference asset in USD at the closes Arena::Quotes values it at, no fees, the last close
  # carried over days without a bar. See docs/adr/0019-arena-benchmark.md.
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
      @asset = Asset.find_by(symbol: symbol)
      @closes = @asset ? in_usd(valued(from: from - CARRY_DAYS, to: to), to: to) : []
    end

    def return_pct(from:, to:)
      entry = close_on(from)
      exit = close_on(to)
      Backtest.return_pct(exit, entry) if entry && exit
    end

    def live_return_pct(from:, to:) = return_pct(from: PricedDay.for(from), to: PricedDay.for(to))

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

    # Quotes judges a close by the two bars before it, so they are read too.
    def valued(from:, to:)
      [nil, nil, *bars(from: from, to: to)].each_cons(3).filter_map do |before, prior, (date, close, volume)|
        point = ExecutionPricesService::PricePoint.new(close:, date:, volume:, prev_close: prior&.second,
                                                       prev_date: prior&.first, prev_volume: prior&.third,
                                                       prev_prev_close: before&.second)
        [date, Quotes.valued_close(@asset, point).first] if date >= from
      end
    end

    def bars(from:, to:)
      values = @asset.asset_values.where("close > 0")
      before = values.where(date: ...from).order(date: :desc).limit(2).select(:date)
      values.where(date: ..to).where("date >= COALESCE((SELECT MIN(date) FROM (#{before.to_sql}) earlier), ?)", from)
            .order(:date).pluck(:date, :close, :volume)
    end

    def in_usd(closes, to:)
      currency = @asset.currency_or_usd
      return closes if currency == "USD"

      fx = Replay::FxRates.new([currency], ends_on: to)
      closes.filter_map do |date, close|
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
