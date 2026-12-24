# frozen_string_literal: true

module Articles
  # Every day the 50-day average of an asset crossed its 200-day average, and what the asset did next.
  class AverageCrossesService
    include Callable
    include ArticleDataQueries

    FAST = 50
    SLOW = 200
    # About 3, 6 and 12 months of sessions.
    HORIZONS = [63, 126, 252].freeze

    Cross = Data.define(:date, :golden, :close, :changes)
    # What followed over one horizon: the median change, and how many times the asset was higher.
    Outcome = Data.define(:change, :rises, :total)
    # +gap+ is how far the fast average stands from the slow one, in percent, and +kept+ the sums of the closes that
    # stay in each at the next close. +outcomes+ has one per horizon after a :golden cross, a :death cross and :any day.
    Result = Data.define(:first_date, :as_of, :series, :gap, :kept, :crosses, :outcomes) do
      def gap_at(next_close)
        fast, slow = [FAST, SLOW].zip(kept).map { |length, sum| (sum + next_close) / length }
        (((fast / slow) - 1) * 100).round(9)
      end

      def last_cross = crosses.last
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
      gaps = gaps(closes)
      crosses = gaps.each_cons(2).with_index(SLOW).filter_map do |(before, after), session|
        cross(bars, session, golden: after.positive?) if before.positive? != after.positive?
      end
      return if crosses.empty?

      Result.new(first_date: bars[SLOW - 1].first, as_of: bars.last.first, series: series_for(asset), gap: gaps.last,
                 kept: [FAST, SLOW].map { |length| closes.last(length - 1).sum },
                 crosses: crosses, outcomes: outcomes(crosses, closes.drop(SLOW - 1)))
    end

    def outcomes(crosses, closes)
      golden, death = crosses.partition(&:golden).map do |found|
        HORIZONS.each_index.map { |index| outcome(found.filter_map { |cross| cross.changes[index] }) }
      end
      any = HORIZONS.map do |sessions|
        outcome(closes.zip(closes.drop(sessions)).filter_map { |from, to| change_percent(from, to) if to })
      end
      { golden: golden, death: death, any: any }
    end

    def outcome(changes)
      Outcome.new(change: Median.of(changes), rises: changes.count(&:positive?), total: changes.size)
    end

    def gaps(closes)
      slow = averages(closes, SLOW)
      slow.zip(averages(closes, FAST).last(slow.size)).map { |pair| change_percent(*pair) }
    end

    def averages(closes, length) = closes.each_cons(length).map { |window| window.sum / length }

    def cross(bars, session, golden:)
      date, close = bars[session]
      Cross.new(date: date, golden: golden, close: close, changes: changes_after(bars, session, HORIZONS))
    end
  end
end
