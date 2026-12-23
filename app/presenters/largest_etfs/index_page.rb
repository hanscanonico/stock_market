# frozen_string_literal: true

module LargestEtfs
  class IndexPage < GroupReturns::IndexPage
    BENCHMARK = "^SP500TR"

    def label(row) = "#{row.name} (#{row.symbol})"
    def months = @months ||= PeriodPage.months
    def quarters = @quarters ||= PeriodPage.quarters
    def years = @years ||= PeriodPage.years
    def benchmark = benchmark_row&.returns&.fetch(period)

    # Compared as shown, so that a reader who counts the rows finds the same number.
    def ahead = changes.count { |change| shown(change) > shown(benchmark) }

    private

    def members = LargestUsEtfs
    def shown(change) = change.round(PRECISIONS.fetch(period))
    def benchmark_row = result.rows.find { |row| row.symbol == BENCHMARK }
    def member_rows = result.rows.reject { |row| row.symbol == BENCHMARK }

    def result
      @result ||= Assets::GroupReturnsService.call(symbols: [*members::SYMBOLS, BENCHMARK])
    end
  end
end
