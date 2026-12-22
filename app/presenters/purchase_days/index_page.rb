# frozen_string_literal: true

module PurchaseDays
  class IndexPage
    YEARS = [10, 20, 30].freeze
    HEADLINE_YEARS = 20
    SHOWN_DAYS = [1, 5, 10, 15, 20, 25, :last].freeze

    Index = Data.define(:name, :symbol, :currency, :dividends, :result) do
      delegate :periods, :last_date, to: :result

      def headline = periods.find { |period| period.years == HEADLINE_YEARS }
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select(&:result)
    end

    def last_date = indexes.map(&:last_date).max

    private

    def sp500 = index("S&P 500", "^SP500TR", "USD", :included)
    def cac40 = index("CAC 40", "^FCHI", "EUR", :excluded)

    def index(name, symbol, currency, dividends)
      result = Assets::PurchaseDaysService.call(symbol: symbol, years: YEARS)
      Index.new(name: name, symbol: symbol, currency: currency, dividends: dividends, result: result)
    end
  end
end
