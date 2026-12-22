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
    # +gap+ is how far the fast average stands from the slow one at the last close, in percent.
    Result = Data.define(:as_of, :series, :gap, :crosses) do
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
      gaps = gaps(bars.map(&:last))
      crosses = gaps.each_cons(2).with_index(SLOW).filter_map do |(before, after), session|
        cross(bars, session, golden: after.positive?) if before.positive? != after.positive?
      end
      return if crosses.empty?

      Result.new(as_of: bars.last.first, series: series_for(asset), gap: gaps.last, crosses: crosses)
    end

    def gaps(closes)
      slow = averages(closes, SLOW)
      slow.zip(averages(closes, FAST).last(slow.size)).map { |pair| change_percent(*pair) }
    end

    def averages(closes, length) = closes.each_cons(length).map { |window| window.sum / length }

    def cross(bars, session, golden:)
      date, close = bars[session]
      changes = HORIZONS.map do |sessions|
        _, later = bars[session + sessions]
        change_percent(close, later) if later
      end
      Cross.new(date: date, golden: golden, close: close, changes: changes)
    end
  end
end
