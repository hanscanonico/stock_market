# frozen_string_literal: true

module Articles
  # What the VIX announced each year, beside the volatility the S&P 500 then had over the next month of sessions.
  class VixYearsService
    include Callable
    include ArticleDataQueries

    SYMBOLS = ["^VIX", "^GSPC"].freeze
    SESSIONS = 21

    Row = Data.define(:year, :average, :highest, :followed)
    Result = Data.define(:as_of, :series, :index, :rows, :average, :followed, :higher_share) do
      def chart = Charts::Columns.new(rows.to_h { |row| [row.year, [row.average, row.followed]] })
    end

    def call
      vix, index = assets = find_assets(SYMBOLS)
      cached("vix_years", assets) { compute(vix, index) } if index
    end

    private

    def compute(vix, index)
      levels = closes_since_last_hole(vix)
      return if levels.empty?

      followed = volatility_after(closes_since_last_hole(index, from: levels.first.first))
      pairs = levels.filter_map { |date, level| [level, followed[date]] if followed[date] }
      return if pairs.empty?

      Result.new(as_of: levels.last.first, series: series_for(vix), index: series_for(index),
                 rows: rows(levels, followed), **overall(pairs))
    end

    def overall(pairs)
      { average: mean(pairs.map(&:first)), followed: mean(pairs.map(&:last)),
        higher_share: 100.0 * pairs.count { |level, followed| level > followed } / pairs.size }
    end

    def rows(levels, followed)
      levels.group_by { |date, _| date.year }.map do |year, closes|
        values = closes.map(&:last)
        Row.new(year: year, average: mean(values), highest: values.max,
                followed: mean(followed.values_at(*closes.map(&:first)).compact))
      end
    end

    # Squared changes, not their spread around the mean: that is the variance the VIX prices.
    def volatility_after(closes)
      squares = closes.each_cons(2).map { |(_, before), (_, after)| Math.log(after / before)**2 }
      closes.map(&:first).zip(squares.each_cons(SESSIONS)).to_h.compact.transform_values do |window|
        Math.sqrt(mean(window) * Assets::VolatilityService::SESSIONS_PER_YEAR) * 100
      end
    end

    def mean(values) = (values.sum / values.size if values.any?)
  end
end
