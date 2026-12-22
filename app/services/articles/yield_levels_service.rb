# frozen_string_literal: true

module Articles
  # What the S&P 500 did in the year after a day, by the level of the 10-year Treasury yield on that day.
  class YieldLevelsService
    include Callable
    include ArticleDataQueries
    include ClosesAhead

    SYMBOLS = ["^TNX", "^GSPC"].freeze
    LIMITS = [2, 3, 4, 5, 6, 8].freeze
    MONTHS = 12

    # +from+ is nil for the lowest level, and +to+ for the highest.
    Row = Data.define(:from, :to, :share_of_days, :rise_share, :median)
    Result = Data.define(:first_date, :as_of, :level, :current, :series, :index, :rows, :overall)

    def call
      yields, index = assets = find_assets(SYMBOLS)
      cached("yield_levels", assets) { compute(yields, index) } if index
    end

    private

    def compute(yields, index)
      levels = closes_since_last_hole(yields)
      @dates, @closes = closes_since_last_hole(index).transpose
      days = days_with_both(levels)
      return if days.none? { |_, _, change| change }

      by_band = days.group_by { |_, level, _| band(level) }
      Result.new(first_date: days.first.first, as_of: levels.last.first, level: levels.last.last,
                 current: band(levels.last.last), series: series_for(yields), index: series_for(index),
                 rows: (0..LIMITS.size).map { |band| row(band, by_band.fetch(band, []), days.size) },
                 overall: outcome(days))
    end

    def days_with_both(levels)
      positions = Array(@dates).each_with_index.to_h
      levels.filter_map { |date, level| [date, level, change_after(positions[date], MONTHS)] if positions[date] }
    end

    def band(level) = LIMITS.count { |limit| level >= limit }

    def row(band, days, total)
      Row.new(from: (LIMITS[band - 1] if band.positive?), to: LIMITS[band],
              share_of_days: 100.0 * days.size / total, **outcome(days))
    end

    def outcome(days)
      changes = days.filter_map(&:last).sort
      return { rise_share: nil, median: nil } if changes.empty?

      { rise_share: 100.0 * changes.count(&:positive?) / changes.size,
        median: changes.values_at((changes.size - 1) / 2, changes.size / 2).sum / 2 }
    end
  end
end
