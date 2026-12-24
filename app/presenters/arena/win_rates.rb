# frozen_string_literal: true

module Arena
  # Whether the strategies that win most often make the most: on one asset, then over every test.
  class WinRates
    SYMBOL = "SPY"
    LIMITS = [0, 35, 50, 70, 100].freeze # in percent; a rate on a limit belongs below it
    # +kept+ and +invested+ are medians: the final amount in percent of what holding left, and the days invested.
    Band = Data.define(:from, :to, :total, :won, :lost, :kept, :invested) do
      def beat_pct = won * 100.0 / total
      def lost_pct = lost * 100.0 / total
    end

    # +results+ are stored tests on a single asset.
    def initialize(results)
      @results = results.select { |result| result.trade_record&.enough? }
    end

    def any? = rows.many?
    def total = @results.size
    def calmer = @results.count(&:fell_less?)

    # From the strategy that wins most often to the one that wins least.
    def rows
      @rows ||= @results.select { |result| result.example_symbol == SYMBOL }
                        .sort_by { |result| [-result.trade_record.win_rate_pct, -result.final_value] }
    end

    # Unless another strategy won as often as one of them, to the percent shown.
    def extremes
      shown = rows.map { |result| result.trade_record.win_rate_pct.round }
      rows.values_at(0, -1) if shown.values_at(0, -1).all? { |rate| shown.one?(rate) }
    end

    # The tests that won more than half of their trades, then the others; nil while either has too few to count.
    def tallies
      sides = @results.partition { |result| result.trade_record.win_rate_pct > 50 }
      sides.map { |side| tally(side) } if sides.all?(&:many?)
    end

    # From the lowest win rates to the highest, without the empty bands.
    def bands
      return @bands if @bands

      inside = @results.group_by { |result| LIMITS.drop(1).find { |to| result.trade_record.win_rate_pct <= to } }
      @bands = LIMITS.each_cons(2).filter_map { |from, to| band(from, to, inside[to]) if inside[to] }
    end

    private

    def tally(results) = { total: results.size, won: results.count(&:beat_holding?) }

    def band(from, to, results)
      Band.new(from: from, to: to, **tally(results), lost: results.count(&:lost?),
               kept: Median.of(results.filter_map(&:share_of_holding_pct)),
               invested: Median.of(results.filter_map { |result| result.trade_record.days_invested_pct }))
    end
  end
end
