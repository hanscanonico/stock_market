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

    # Wilder's average keeps a trace of every close: past this many, far less than the guide shows.
    REMEMBERED = 400

    Bar = Data.define(:close)
    Signal = Data.define(:date, :close, :changes)
    Extreme = Data.define(:date, :oversold)
    Result = Data.define(:as_of, :series, :value, :last_extreme, :signals, :last_closes) do
      def since(year) = signals.select { |signal| signal.date.year >= year }

      # That of the last of the next sessions if they closed at +prices+.
      def value_after(*prices) = RsiSignalsService.values([*last_closes, *prices]).last
    end

    def self.values(closes)
      bars = closes.map { |close| Bar.new(close) }
      Indicators::RsiCalculatorService.call(asset_values: bars, period: PERIOD).fetch(:value)
    end

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("rsi_signals_and_closes", [asset]) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      closes = bars.map(&:last)
      values = self.class.values(closes)
      return if values.last.nil?

      Result.new(as_of: bars.last.first, series: series_for(asset), value: values.last,
                 last_extreme: last_extreme(bars, values), signals: signals(bars, values),
                 last_closes: closes.last(REMEMBERED))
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
