# frozen_string_literal: true

module WallStreetForecasts
  class IndexPage
    STUDY = "wall_street_forecasts"
    SYMBOL = "^GSPC"
    USUAL_SINCE = 1950

    def self.change(level, from) = ((level / from.to_f) - 1) * 100

    # Changes in %, from +start+, the last close of the year before. +change+ is the year so far while +ytd+.
    Year = Data.define(:forecast, :start, :change, :ytd, :usual) do
      delegate :year, :level, to: :forecast

      def said = IndexPage.change(level, start)
      def full? = !ytd
      def miss = (said - change).abs
      def usual_miss = (usual - change).abs
      # Rounded as shown, so that a tie on the page is no win.
      def usual_closer? = full? && usual_miss.round(1) < miss.round(1)
      def banks_closer? = full? && miss.round(1) < usual_miss.round(1)
    end

    # Within a point, so few years can't tell the two guesses apart.
    SAME_MISS = 1.0

    Record = Data.define(:years) do
      def total = years.size
      def miss = years.sum(&:miss) / total
      def usual_miss = years.sum(&:usual_miss) / total
      def rises_said = years.count { |year| year.said.positive? }
      def rises = years.count { |year| year.change.positive? }

      def comparison
        gap = (miss.round(1) - usual_miss.round(1)).round(1)
        return :similar if gap.abs < SAME_MISS

        gap.positive? ? :further : :closer
      end
    end

    # +start+ is the last close of the year before, or while it is under way its newest, of +as_of+.
    Outlook = Data.define(:outlook, :start, :as_of, :usual) do
      delegate :year, :targets, :level, to: :outlook

      def said(level = self.level) = IndexPage.change(level, start)
      def usual_level = start * (1 + (usual / 100))
      def gap(level, live) = IndexPage.change(level, live.price)
      def passed?(level, live) = !gap(level, live).positive?
      def passed(live) = targets.count { |target| passed?(target.level, live) }
    end

    Followed = Data.define(:symbol, :year, :outlook)

    def self.build = new

    def last_date = returns&.as_of

    # Newest first.
    def years
      @years ||= forecasts.filter_map do |forecast|
        row = rows[forecast.year]
        start = full_row(forecast.year - 1)&.close
        usual = usual_before(forecast.year)
        next unless row && start && usual

        Year.new(forecast: forecast, start: start, change: row.change, ytd: row.ytd, usual: usual)
      end
    end

    def record = (Record.new(years: full_years) if full_years.any?)

    # Oldest first. A year without a forecast keeps its column, so that the years stay evenly spaced.
    def chart
      return if full_years.empty?

      said = full_years.to_h { |year| [year.year, year.said] }
      Charts::Columns.new((said.keys.min..said.keys.max).index_with { |year| [rows[year]&.change, said[year]] })
    end

    def current = years.find(&:ytd)

    def outlook
      return @outlook if defined?(@outlook)

      @outlook = (followed_outlook unless full_row(newest_outlook.year))
    end

    def indexes
      year = current && LiveQuotes::IndexYear.new(symbol: SYMBOL, year: current.year, change: current.change,
                                                  last_date: last_date)
      year || outlook ? [Followed.new(symbol: SYMBOL, year: year, outlook: outlook)] : []
    end

    def forecasts = WallStreetTargets.forecasts.reverse

    private

    def newest_outlook = WallStreetTargets.newest_outlook

    def followed_outlook
      before = rows[newest_outlook.year - 1]
      return unless before

      Outlook.new(outlook: newest_outlook, start: before.close, as_of: (last_date if before.ytd),
                  usual: usual_before(newest_outlook.year))
    end

    def full_years = @full_years ||= years.select(&:full?)
    def full_row(year) = rows[year]&.then { |row| row unless row.ytd }

    # The average yearly change since USUAL_SINCE, of the years over by +year+.
    def usual_before(year)
      changes = rows.values.select { |row| !row.ytd && row.year.between?(USUAL_SINCE, year - 1) }.map(&:change)
      ChangeSummary.of(changes).average
    end

    def rows = @rows ||= (returns&.rows || []).index_by(&:year)

    def returns
      return @returns if defined?(@returns)

      @returns = Articles::CalendarReturnsService.call(symbol: SYMBOL)
    end
  end
end
