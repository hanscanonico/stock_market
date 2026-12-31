# frozen_string_literal: true

module Articles
  # Two funds side by side over every full calendar year they share.
  class YearlyDuelService
    include Callable

    Row = Data.define(:year, :first, :second) do
      # As the table rounds them, so that no reader finds a different count.
      def leader
        return if first.round(1) == second.round(1)

        first > second ? :first : :second
      end
    end
    Result = Data.define(:first, :second, :rows) do
      def second_ahead = rows.count { |row| row.leader == :second }
      def chart = Charts::Columns.new(rows.to_h { |row| [row.year, [row.first, row.second]] })
    end

    def initialize(first:, second:)
      @symbols = [first, second]
    end

    def call
      first, second = @symbols.map { |symbol| CalendarReturnsService.call(symbol: symbol) }
      return if first.nil? || second.nil?

      seconds = second.full_years.to_h { |row| [row.year, row.change] }
      rows = first.full_years.filter_map do |row|
        Row.new(year: row.year, first: row.change, second: seconds[row.year]) if seconds.key?(row.year)
      end
      Result.new(first: first.series, second: second.series, rows: rows) if rows.any?
    end
  end
end
