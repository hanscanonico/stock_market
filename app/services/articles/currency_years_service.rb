# frozen_string_literal: true

module Articles
  # A dollar series year by year, in dollars and as an investor whose money is in another currency lived it.
  class CurrencyYearsService
    include Callable

    Row = Data.define(:year, :ytd, :dollars, :converted) do
      # What the US dollar did against that currency.
      def exchange = (((100 + converted) / (100 + dollars)) - 1) * 100
    end
    # +as_of+ is the day of the last rate, which can be older than the last close, that of +session_date+.
    Result = Data.define(:as_of, :session_date, :series, :rows) do
      def full_years = rows.reject(&:ytd)
      def chart = Charts::Columns.new(rows.to_h { |row| [row.year, [row.dollars, row.converted]] })

      def average(currency)
        growth = full_years.map { |row| 1 + (row.public_send(currency) / 100) }.inject(:*)
        ((growth**(1.0 / full_years.size)) - 1) * 100
      end
    end

    def initialize(symbol:, currency:)
      @symbol = symbol
      @currency = currency
    end

    def call
      dollars = CalendarReturnsService.call(symbol: @symbol)
      converted = CalendarReturnsService.call(symbol: @symbol, currency: @currency)
      return unless dollars && converted

      Result.new(as_of: converted.as_of, session_date: dollars.as_of, series: converted.series,
                 rows: rows(dollars.rows.index_by(&:year), converted.rows))
    end

    private

    def rows(dollars, converted)
      converted.filter_map do |row|
        in_dollars = dollars[row.year]
        Row.new(year: row.year, ytd: row.ytd, dollars: in_dollars.change, converted: row.change) if in_dollars
      end
    end
  end
end
