# frozen_string_literal: true

module HalfYears
  class IndexPage
    STUDY = "half_years"
    AMOUNT = 10_000
    RECENT_YEARS = Assets::CalendarMonthsService::RECENT_YEARS

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select do |index|
        index.result && index.summers.total.positive? && index.winters.total.positive?
      end
    end

    def last_date = indexes.map(&:last_date).max
    def famous_patterns = FamousPatterns::IndexPage.outcomes_of(:november_to_april)

    private

    def cac40 = index(:cac40, "CAC 40", "^FCHI", "EUR")
    def sp500 = index(:sp500, "S&P 500", "^GSPC", "USD")

    def index(key, name, symbol, currency)
      result = Assets::HalfYearsService.call(symbol: symbol)
      Index.new(key: key, name: name, symbol: symbol, currency: currency, result: result)
    end
  end
end
