# frozen_string_literal: true

module CalendarMonths
  class IndexPage
    STUDY = "calendar_months"
    Index = Data.define(:name, :symbol, :result) do
      delegate :first_month, :last_month, :months, :halves, to: :result

      def best_month = averages.max_by(&:last).first
      def worst_month = averages.min_by(&:last).first
      def average(month) = averages.fetch(month)
      def chart = Charts::Columns.new(months.transform_values { [it.all_years.average, it.recent_years.average] })
      def rally_in(year) = result.rallies[year]
      def rally_over(years) = ChangeSummary.of(result.rallies.values_at(*years).compact)
      def month_so_far(live) = LiveQuotes::PeriodSoFar.newest_of(result.month_under_way, live)
      def rally_so_far(live) = LiveQuotes::PeriodSoFar.of(result.rally_under_way, live)

      private

      def averages = months.transform_values { |row| row.all_years.average }.compact
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select(&:result)
    end

    def last_date = indexes.map { |index| index.result.last_date }.max

    def rally_years
      indexes.flat_map { |index| index.result.rallies.keys }.uniq.max(Assets::CalendarMonthsService::WINTERS)
    end

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC")

    def index(name, symbol)
      Index.new(name: name, symbol: symbol, result: Assets::CalendarMonthsService.call(symbol: symbol))
    end
  end
end
