# frozen_string_literal: true

module Sectors
  class YearLeaders
    # Changes are rounded as shown, so that a reader who counts the rows finds the same numbers.
    Sector = Data.define(:symbol, :change, :next_change, :next_benchmark, :next_best) do
      def followed? = !next_change.nil?
      def ahead_after? = followed? && next_change > next_benchmark
      def next_gap = (next_change - next_benchmark).round(1)
      def best_again? = next_best == symbol
    end
    Year = Data.define(:year, :best, :worst, :benchmark)

    def initialize(symbols:, benchmark:)
      @symbols = symbols
      @benchmark = benchmark
    end

    delegate :any?, to: :followed

    def years = @years ||= changes.keys.reverse.map { |year| year_of(year) }
    def followed = years.select { |year| year.best.followed? }
    def best_ahead_after = followed.count { |year| year.best.ahead_after? }
    def worst_ahead_after = followed.count { |year| year.worst.ahead_after? }
    def chart = Charts::Columns.new(followed.reverse.to_h { |year| [year.year, [year.best.next_gap]] })
    def best_again = followed.count { |year| year.best.best_again? }

    private

    def year_of(year)
      best, worst = changes[year].minmax_by { |_, change| -change }
      Year.new(year: year, best: sector(best, year + 1), worst: sector(worst, year + 1),
               benchmark: benchmark_changes[year])
    end

    def sector((symbol, change), next_year)
      after = changes[next_year]
      Sector.new(symbol: symbol, change: change, next_change: after&.fetch(symbol),
                 next_benchmark: (benchmark_changes[next_year] if after), next_best: after&.max_by(&:last)&.first)
    end

    # { year => { symbol => change } }
    def changes = @changes ||= benchmark_changes.keys.index_with { |year| sectors_of(year) }.compact

    # Nil while a sector lacks the year: in the first hours of January, the funds get its last close one by one.
    def sectors_of(year)
      sectors = funds.select { |_, fund| fund.keys.first <= year }.transform_values { |fund| fund[year] }
      sectors if sectors.any? && sectors.values.all?
    end

    def funds = @funds ||= @symbols.index_with { |symbol| yearly_changes(symbol) }.compact_blank
    def benchmark_changes = @benchmark_changes ||= yearly_changes(@benchmark)

    def yearly_changes(symbol)
      years = Articles::CalendarReturnsService.call(symbol: symbol)&.full_years || []
      years.to_h { |row| [row.year, row.change.round(1)] }
    end
  end
end
