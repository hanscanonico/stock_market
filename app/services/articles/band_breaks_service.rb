# frozen_string_literal: true

module Articles
  # Where an asset stood after its first close outside the Bollinger Bands, beside every session.
  class BandBreaksService
    include Callable
    include ArticleDataQueries

    PERIOD = 20
    # Sessions, the horizons of the RSI and MACD guides.
    HORIZONS = [20, 60].freeze
    # Enough sessions before the first year for the bands of its first day.
    WARMUP = 2.months

    Bar = Data.define(:close)
    Outcome = Data.define(:cases, :medians, :share_higher)
    Result = Data.define(:series, :from, :to, :outcomes)

    def initialize(symbol:, since:)
      @symbol = symbol
      @first_day = Date.new(since)
    end

    def call
      asset = find_assets([@symbol]).first
      cached("band_breaks", [asset], @first_day) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset, from: @first_day - WARMUP)
      sessions = (PERIOD...(bars.size - HORIZONS.max)).select { |session| bars[session].first >= @first_day }
      groups = grouped(sessions, sides(bars))
      return if groups.values.any?(&:empty?)

      Result.new(series: series_for(asset), from: bars[sessions.first].first, to: bars[sessions.last].first,
                 outcomes: groups.transform_values { |cases| outcome(bars, cases) })
    end

    def grouped(sessions, sides)
      first_outside = sessions.group_by { |session| sides[session] if sides[session - 1] == :inside }
      { any: sessions, lower: first_outside.fetch(:lower, []), upper: first_outside.fetch(:upper, []) }
    end

    def sides(bars)
      closes = bars.map { |_, close| Bar.new(close) }
      bands = Indicators::BollingerBandsCalculatorService.call(asset_values: closes, period: PERIOD)
      bars.zip(bands[:lower], bands[:upper]).map { |(_, close), lower, upper| side(close, lower, upper) if lower }
    end

    def side(close, lower, upper)
      return :lower if close < lower

      close > upper ? :upper : :inside
    end

    def outcome(bars, sessions)
      by_horizon = sessions.map { |session| changes_after(bars, session, HORIZONS) }.transpose
      Outcome.new(cases: sessions.size, medians: by_horizon.map { |changes| Median.of(changes) },
                  share_higher: 100.0 * by_horizon.first.count(&:positive?) / sessions.size)
    end
  end
end
