# frozen_string_literal: true

module Articles
  # A leveraged fund beside a plain fund on the same index, whose yearly change is also shown times the daily multiple.
  class LeveragedYearsService
    include Callable

    Row = Data.define(:year, :plain, :multiplied, :leveraged) do
      def short? = leveraged < multiplied
    end
    Result = Data.define(:plain, :leveraged, :rows) do
      def short_count = rows.count(&:short?)
      def chart = Charts::Columns.new(rows.to_h { |row| [row.year, [row.leveraged, row.multiplied]] })
    end

    def initialize(plain:, leveraged:, times:)
      @plain = plain
      @leveraged = leveraged
      @times = times
    end

    def call
      duel = YearlyDuelService.call(first: @plain, second: @leveraged)
      Result.new(plain: duel.first, leveraged: duel.second, rows: duel.rows.map { |year| row(year) }) if duel
    end

    private

    # Multiplied after rounding, so that a reader who checks the table finds the same figure.
    def row(year)
      plain = year.first.round(1)
      Row.new(year: year.year, plain: plain, multiplied: (plain * @times).round(1), leveraged: year.second.round(1))
    end
  end
end
