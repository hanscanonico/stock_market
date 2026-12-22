# frozen_string_literal: true

module Articles
  class RsiSignalsService
    include Callable
    include ArticleDataQueries

    PERIOD = 14
    OVERSOLD = 30
    OVERBOUGHT = 70
    # Sessions, the horizons of the guide's own study.
    HORIZONS = [20, 60].freeze

    Bar = Data.define(:date, :close)
    Signal = Data.define(:date, :close, :changes)
    Extreme = Data.define(:date, :oversold)
    Result = Data.define(:as_of, :series, :value, :last_extreme, :signals) do
      def since(year) = signals.select { |signal| signal.date.year >= year }
    end

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("rsi_signals", [asset]) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      values = rsi(bars)
      return if values.last.nil?

      Result.new(as_of: bars.last.first, series: series_for(asset), value: values.last,
                 last_extreme: last_extreme(bars, values), signals: signals(bars, values))
    end

    def rsi(bars)
      asset_values = bars.map { |bar| Bar.new(*bar) }
      Indicators::RsiCalculatorService.call(asset_values: asset_values, period: PERIOD).fetch(:value)
    end

    def last_extreme(bars, values)
      session = values.rindex { |value| value && !value.between?(OVERSOLD, OVERBOUGHT) }
      Extreme.new(date: bars[session].first, oversold: values[session] < OVERSOLD) if session
    end

    def signals(bars, values)
      values.each_cons(2).with_index(1).filter_map do |(before, after), session|
        next unless before && after && before >= OVERSOLD && after < OVERSOLD

        date, close = bars[session]
        Signal.new(date: date, close: close, changes: changes_after(bars, session, HORIZONS))
      end
    end
  end
end
