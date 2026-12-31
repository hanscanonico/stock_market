# frozen_string_literal: true

module MonthlyPlans
  class IndexPage
    Index = Data.define(:name, :symbol, :currency, :dividends, :result) do
      delegate :last_date, :periods, to: :result

      def shortest = periods.first
      def starts = result.starts.reverse

      # Oldest first, with what was paid in marked across what it became.
      def chart = Charts::Columns.new(result.starts.to_h { [it.year, [it.value, it.paid]] })
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select { |index| index.result&.periods.present? }
    end

    def last_date = indexes.map(&:last_date).max

    private

    def sp500 = index("S&P 500", "^SP500TR", "USD", :included)
    def cac40 = index("CAC 40", "^FCHI", "EUR", :excluded)

    def index(name, symbol, currency, dividends)
      result = Assets::MonthlyPlansService.call(symbol: symbol)
      Index.new(name: name, symbol: symbol, currency: currency, dividends: dividends, result: result)
    end
  end
end
