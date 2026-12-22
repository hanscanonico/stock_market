# frozen_string_literal: true

module CalendarMonths
  class IndexPage
    Index = Data.define(:name, :symbol, :result) do
      delegate :first_month, :last_month, :months, :halves, to: :result

      def best_month = averages.max_by(&:last).first
      def worst_month = averages.min_by(&:last).first
      def average(month) = averages.fetch(month)
      def rally_in(year) = result.rallies[year]
      def rally_over(years) = ChangeSummary.of(result.rallies.values_at(*years).compact)

      private

      def averages = months.transform_values { |row| row.all_years.average }
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select(&:result)
    end

    def last_date = indexes.map(&:last_month).max&.end_of_month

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
