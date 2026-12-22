# frozen_string_literal: true

module RecordHighs
  class IndexPage
    YEARS_SHOWN = 10

    Index = Data.define(:name, :symbol, :result) do
      delegate :counted_from, :last_date, :last_close, :record_on, :record_close, :total, :longest_wait, :horizons,
               to: :result

      def at_record? = last_date == record_on
      def below_record = ((last_close / record_close) - 1) * 100
      def share = total * 100.0 / result.sessions
      def five_years_known? = horizons.fetch(60).after_record.total.positive?

      # Nil for a year its prices never reached.
      def records_in(year) = (result.by_year.fetch(year, 0) if year <= last_date.year)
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
    def years = last_date.year.downto(last_date.year - YEARS_SHOWN + 1)

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC")

    def index(name, symbol)
      Index.new(name: name, symbol: symbol, result: Assets::RecordHighsService.call(symbol: symbol))
    end
  end
end
