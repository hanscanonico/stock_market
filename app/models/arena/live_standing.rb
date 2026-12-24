# frozen_string_literal: true

module Arena
  # Where an open round stands at the prices of the moment. It answers the same questions as a Standing.
  LiveStanding = Data.define(:round, :marks, :benchmark_price) do
    def value = Valuation.sum(marks, cash: round.cash_balance)
    def return_pct = round.return_pct_at(value)

    def benchmark_return_pct(benchmark: Benchmark.new(from: round.started_on, to: Date.current))
      benchmark.return_to(benchmark_price, from: round.started_on)
    end
  end
end
