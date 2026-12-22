# frozen_string_literal: true

module NextYears
  class IndexPage
    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select { |index| index.finished.any? }
    end

    def last_date = indexes.map(&:last_date).max

    private

    def cac40 = index(:cac40, "CAC 40", "^FCHI")
    def sp500 = index(:sp500, "S&P 500", "^GSPC")

    def index(key, name, symbol)
      Index.new(key: key, name: name, symbol: symbol, result: Articles::CalendarReturnsService.call(symbol: symbol))
    end
  end
end
