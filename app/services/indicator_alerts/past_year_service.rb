# frozen_string_literal: true

module IndicatorAlerts
  # The closes of the past year at which a condition held, as an alert on it would have found it. Nil if none can tell.
  class PastYearService
    include Callable

    # +days+ counts the closes that can tell. +since+ is the first of them in a history too short to cover the year.
    Result = Data.define(:dates, :days, :since)

    def initialize(condition:, asset:)
      @condition = condition
      @asset = asset
    end

    def call
      states = closes.reject { |_, state| state == :cant_tell }
      return if states.empty?

      first = states.keys.first
      Result.new(dates: states.select { |_, state| state == :holds }.keys, days: states.size,
                 since: (first if first > closes.keys.last - 1.year + 1.week))
    end

    private

    # { date => :holds, :does_not_hold or :cant_tell }
    def closes
      @closes ||= begin
        left, right = @condition.indicator_specs.map { |spec| Indicators::DailyReadingsService.call(asset: @asset, spec: spec) }
        threshold = [@condition.threshold.to_f] * 2
        left.to_h { |date, values| [date, @condition.state_for(values, right ? right[date] : threshold)] }
      end
    end
  end
end
