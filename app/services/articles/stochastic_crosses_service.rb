# frozen_string_literal: true

module Articles
  # What followed each move of a market's slow %K into the overbought and oversold zones.
  class StochasticCrossesService
    include Callable
    include CrossOutcomes

    PERIOD = 14
    OVERBOUGHT = 80
    OVERSOLD = 20

    private

    def indicator_lines(bars)
      { slow_k: Indicators::StochasticCalculatorService.call(asset_values: bars, period: PERIOD)[:k] }
    end

    def crossing_days(days, slow_k:)
      { overbought: rises_above(OVERBOUGHT, slow_k, days), oversold: falls_below(OVERSOLD, slow_k, days) }
    end
  end
end
