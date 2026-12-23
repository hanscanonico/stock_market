# frozen_string_literal: true

module Articles
  # What followed each rise of a market's ADX above 25, by the direction of the trend.
  class AdxCrossesService
    include Callable
    include CrossOutcomes

    PERIOD = 14
    TREND = 25

    private

    def indicator_lines(bars) = Indicators::AdxCalculatorService.call(asset_values: bars, period: PERIOD)

    def crossing_days(days, adx:, plus_di:, minus_di:)
      up, down = rises_above(TREND, adx, days).partition { |day| plus_di[day] > minus_di[day] }
      { up: up, down: down }
    end
  end
end
