# frozen_string_literal: true

module IndicatorAlerts
  # The closes of the past year at which a condition began to hold, as an alert on it would have found it. Nil without
  # two values in a row to compare.
  class PastYearService
    include Callable
    include CachedRead

    DAYS = 367
    # +since+ is set for a history too short to cover the year.
    Result = Data.define(:dates, :since, :holds)

    def initialize(condition:, asset:)
      @condition = condition
      @asset = asset
      @right = Indicators::IndicatorSpec.compare(condition)
    end

    def call
      cache_read("alert_past_year", @asset.cache_fingerprint, @condition.indicator_specs.map(&:spec_key),
                 @condition.comparator, @condition.threshold.to_s) { result }
    end

    private

    def result
      return if (days = readable_days).empty?

      met = days.select { |day| begins?(day) }
      Result.new(dates: met.map(&:first), since: (days.first.first if days.first.first > year_start + 1.week),
                 holds: level.met?(curr_left: days.last[2], curr_right: days.last[4]))
    end

    # [[date, previous left, left, previous right, right]]
    def readable_days
      left = series(Indicators::IndicatorSpec.left(@condition))
      right = @right ? series(@right) : Array.new(rows.size, @condition.threshold.to_f)
      rows.each_index.drop(1).filter_map do |i|
        day = [rows[i].date, left[i - 1], left[i], right[i - 1], right[i]]
        day if day.first > year_start && day.all?
      end
    end

    def begins?((_date, prev_left, curr_left, prev_right, curr_right))
      crossing.met?(curr_left: curr_left, curr_right: curr_right, prev_left: prev_left, prev_right: prev_right)
    end

    def crossing = Indicators::Comparator.fetch(Indicators::Comparator.crossing(@condition.comparator))
    def level = Indicators::Comparator.fetch(Indicators::Comparator.level(@condition.comparator))
    def year_start = @year_start ||= rows.last.date - 1.year

    def rows
      @rows ||= Assets::Value.trailing_by_asset(
        [@asset.id], DAYS + Indicators::ConditionEvaluationService.rows_needed(@condition)
      ).fetch(@asset.id, [])
    end

    def series(spec)
      Indicators::SeriesResolverService.call(asset_values: rows, kind: spec.kind, period: spec.period,
                                             params: spec.params, output: spec.output)
    end
  end
end
