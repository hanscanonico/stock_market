# frozen_string_literal: true

module GroupReturns
  # Funds beside the S&P 500 with dividends, which stays out of their ranking.
  class BenchmarkedPage < IndexPage
    BENCHMARK = "^SP500TR"

    def benchmark = compared_rows.find { |row| row.symbol == BENCHMARK }&.returns&.fetch(period)
    def summary? = benchmark.present? && super

    # Compared as shown, so that a reader who counts the rows finds the same number.
    def ahead = changes.count { |change| shown(change) > shown(benchmark) }

    private

    def shown(change) = change.round(PRECISIONS.fetch(period))
    def changes = @changes ||= members_of(compared_rows).filter_map { |row| row.returns[period] }
    def member_rows = members_of(priced_rows)
    def compared_rows = priced_rows
    def members_of(rows) = rows.reject { |row| row.symbol == BENCHMARK }

    def result
      @result ||= Assets::GroupReturnsService.call(symbols: [*symbols, BENCHMARK])
    end
  end
end
