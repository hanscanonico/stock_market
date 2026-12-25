# frozen_string_literal: true

module Indicators
  # What a series was on each day of the past year, as an alert read it then: from its own window, ending on that day
  # (GLOSSARY.md, evaluated bar). { date => [value of the day before, value] }
  class DailyReadingsService
    include Callable
    include CachedRead

    MOST_DAYS = 367

    def initialize(asset:, spec:)
      @asset = asset
      @spec = spec
      @window = ConditionEvaluationService.window_for(spec)
    end

    def call
      cache_read("daily_readings", @asset.cache_fingerprint, @spec.spec_key) { readings }
    end

    private

    def readings
      rows = Assets::Value.trailing_by_asset([@asset.id], MOST_DAYS + @window).fetch(@asset.id, [])
      return {} if rows.empty?

      first = rows.index { |row| row.date > rows.last.date - 1.year }
      (first...rows.size).to_h { |i| [rows[i].date, series(rows[[i - @window + 1, 0].max..i]).values_at(-2, -1)] }
    end

    def series(rows)
      SeriesResolverService.call(asset_values: rows, kind: @spec.kind, period: @spec.period, params: @spec.params,
                                 output: @spec.output)
    end
  end
end
