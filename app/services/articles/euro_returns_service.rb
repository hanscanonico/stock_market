# frozen_string_literal: true

module Articles
  # A dollar series year by year, in dollars and as an investor whose money is in euros lived it.
  class EuroReturnsService
    include Callable

    DOLLARS_PER_EURO = "EURUSD=X"

    Row = Data.define(:year, :ytd, :dollars, :euros)
    Result = Data.define(:as_of, :series, :rows) do
      def full_years = rows.reject(&:ytd)

      def average(currency)
        growth = full_years.map { |row| 1 + (row.public_send(currency) / 100) }.inject(:*)
        ((growth**(1.0 / full_years.size)) - 1) * 100
      end
    end

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      dollars = CalendarReturnsService.call(symbol: @symbol)
      euros = CalendarReturnsService.call(symbol: @symbol, divided_by: DOLLARS_PER_EURO)
      return unless dollars && euros

      Result.new(as_of: euros.as_of, series: euros.series, rows: rows(dollars.rows.index_by(&:year), euros.rows))
    end

    private

    def rows(dollars, euros)
      euros.filter_map do |row|
        in_dollars = dollars[row.year]
        Row.new(year: row.year, ytd: row.ytd, dollars: in_dollars.change, euros: row.change) if in_dollars
      end
    end
  end
end
