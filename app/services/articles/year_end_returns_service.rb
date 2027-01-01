# frozen_string_literal: true

module Articles
  # Returns per year from the last close of a year to that of a later one, worked out like the trailing table so
  # that both agree on the day of that close. The year is the newest one whose last close every series has.
  class YearEndReturnsService
    include Callable

    Session = Data.define(:date) { include Assets::SessionMonths }

    Result = Data.define(:year, :cells) do
      def rate(symbol, years) = cells.fetch([symbol, years]).annualized

      def growth(symbol, years) = 1 + (cells.fetch([symbol, years]).total / 100)
    end

    # +periods+ is { symbol => [years] }: every figure that the sentences give.
    def initialize(periods:)
      @periods = periods
    end

    # A hole in the history keeps the year before.
    def call
      year = last_finished_year
      year && (result(year) || result(year - 1))
    end

    private

    def last_finished_year
      dates = Asset.where(symbol: @periods.keys).pluck(:current_price_date)
      Session.new(date: dates.min).last_finished_year if dates.size == @periods.size && dates.all?
    end

    def result(year)
      trailing = TrailingReturnsService.call(symbols: @periods.keys, years: @periods.values.flatten.uniq,
                                             to: Date.new(year).end_of_year)
      rows = trailing.rows.index_by(&:years)
      cells = @periods.flat_map { |symbol, years| years.map { [[symbol, it], rows[it].cells[symbol]] } }.to_h
      Result.new(year: year, cells: cells) if cells.values.all?
    end
  end
end
