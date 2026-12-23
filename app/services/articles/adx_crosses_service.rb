# frozen_string_literal: true

module Articles
  # How often a market was higher some sessions after its ADX rose above 25, beside any day.
  class AdxCrossesService
    include Callable
    include ArticleDataQueries

    PERIOD = 14
    TREND = 25
    SESSIONS = 20
    FROM = Date.new(1990, 1, 1)

    Bar = Data.define(:date, :high, :low, :close)
    Share = Data.define(:cases, :percent)
    # +up+ and +down+ are the crosses with +DI and with −DI on top.
    Result = Data.define(:as_of, :series, :since, :up, :down, :any)

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("adx_crosses", [asset]) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = bars_since_last_hole(asset)
      lines = Indicators::AdxCalculatorService.call(asset_values: bars, period: PERIOD)
      rises = bars.each_cons(SESSIONS + 1).map { |window| window.last.close > window.first.close }
      days = rises.each_index.select { |day| lines[:adx][day] }
      up, down = crosses(days, **lines)
      return if up.empty? || down.empty?

      Result.new(as_of: bars.last.date, series: series_for(asset), since: bars.first.date.year,
                 up: share(rises, up), down: share(rises, down), any: share(rises, days))
    end

    def bars_since_last_hole(asset)
      rows = asset.asset_values.where(date: FROM..).order(:date).pluck(:date, :high, :low, :close)
      contiguous_segments(rows).last.to_a.map { |row| Bar.new(*row) }
    end

    def crosses(days, adx:, plus_di:, minus_di:)
      crosses = days.each_cons(2).filter_map { |before, day| day if adx[before] <= TREND && adx[day] > TREND }
      crosses.partition { |day| plus_di[day] > minus_di[day] }
    end

    def share(rises, days)
      Share.new(cases: days.size, percent: days.count { |day| rises[day] } * 100.0 / days.size)
    end
  end
end
