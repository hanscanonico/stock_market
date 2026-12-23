# frozen_string_literal: true

module Arena
  # Whether the strategies that win most often make the most: on one asset, then over every test.
  class WinRates
    SYMBOL = "SPY"

    # +results+ are stored tests on a single asset.
    def initialize(results)
      @results = results.select { |result| result.trade_record&.enough? }
    end

    def any? = rows.many?

    # From the strategy that wins most often to the one that wins least.
    def rows
      @rows ||= @results.select { |result| result.example_symbol == SYMBOL }
                        .sort_by { |result| [-result.trade_record.win_rate_pct, -result.final_value] }
    end

    # Unless they all won as often, to the percent shown.
    def extremes
      most, least = rows.values_at(0, -1)
      [most, least] if most.trade_record.win_rate_pct.round > least.trade_record.win_rate_pct.round
    end

    # The tests that won more than half of their trades, then the others; nil while either has too few to count.
    def tallies
      sides = @results.partition { |result| result.trade_record.win_rate_pct > 50 }
      sides.map { |side| tally(side) } if sides.all?(&:many?)
    end

    private

    def tally(results) = { total: results.size, won: results.count(&:beat_holding?) }
  end
end
