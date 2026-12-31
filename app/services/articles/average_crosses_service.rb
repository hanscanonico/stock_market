# frozen_string_literal: true

module Articles
  # Every day the 50-day average of an asset crossed its 200-day average, and what the asset did next.
  class AverageCrossesService
    include Callable
    include ArticleDataQueries

    LENGTHS = [AverageGaps::FAST, AverageGaps::SLOW].freeze
    # About 3, 6 and 12 months of sessions.
    HORIZONS = [63, 126, 252].freeze

    Cross = Data.define(:date, :golden, :close, :changes)
    # +gap+ is how far the fast average stands from the slow one, in percent, and +kept+ the sums of the closes that
    # stay in each at the next close. +outcomes+ has one per horizon after a :golden cross, a :death cross and :any day.
    Result = Data.define(:first_date, :as_of, :series, :gap, :kept, :crosses, :outcomes) do
      def gap_at(next_close)
        fast, slow = LENGTHS.zip(kept).map { |length, sum| (sum + next_close) / length }
        (((fast / slow) - 1) * 100).round(9)
      end

      def last_cross = crosses.last
      def next_cross_golden? = !last_cross.golden
      def since(year) = crosses.select { |cross| cross.date.year >= year }
    end

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("average_crosses", [asset]) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      closes = bars.map(&:last)
      gaps = AverageGaps.of(closes)
      crosses = AverageGaps.crosses(gaps).map { |session, golden| cross(bars, session, golden: golden) }
      return if crosses.empty?

      Result.new(first_date: bars[AverageGaps::SLOW - 1].first, as_of: bars.last.first, series: series_for(asset),
                 gap: gaps.last, kept: LENGTHS.map { |length| closes.last(length - 1).sum },
                 crosses: crosses, outcomes: outcomes(crosses, closes.drop(AverageGaps::SLOW - 1)))
    end

    def outcomes(crosses, closes)
      golden, death = crosses.partition(&:golden).map do |found|
        HORIZONS.each_index.map { |index| EventOutcome.of(found.filter_map { |cross| cross.changes[index] }) }
      end
      any = HORIZONS.map { |sessions| EventOutcome.of(changes_over(closes, sessions)) }
      { golden: golden, death: death, any: any }
    end

    def cross(bars, session, golden:)
      date, close = bars[session]
      Cross.new(date: date, golden: golden, close: close, changes: changes_after(bars, session, HORIZONS))
    end
  end
end
