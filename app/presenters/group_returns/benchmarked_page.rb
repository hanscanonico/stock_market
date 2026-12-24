# frozen_string_literal: true

module GroupReturns
  # Funds beside the S&P 500 with dividends, which stays out of their ranking.
  class BenchmarkedPage < IndexPage
    BENCHMARK = "^SP500TR"

    def benchmark = benchmark_row&.returns&.fetch(period)

    # Compared as shown, so that a reader who counts the rows finds the same number.
    def ahead = changes.count { |change| shown(change) > shown(benchmark) }

    private

    def shown(change) = change.round(PRECISIONS.fetch(period))
    def benchmark_row = result.rows.find { |row| row.symbol == BENCHMARK }
    def member_rows = result.rows.reject { |row| row.symbol == BENCHMARK }

    def result
      @result ||= Assets::GroupReturnsService.call(symbols: [*symbols, BENCHMARK])
    end
  end
end
