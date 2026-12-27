# frozen_string_literal: true

module Assistant
  # What an answer says of a backtest, in percent and in fake dollars.
  module BacktestFacts
    include StrategyTerms

    private

    def facts_of_backtest(backtest)
      { status: backtest.display_status, **strategy_of(backtest), from: backtest.starts_on, to: backtest.ends_on,
        rounds: backtest.horizon, result: (result_of(backtest) if backtest.status_succeeded?),
        asked_on: backtest.created_at.to_date, page: address_of(:arena_backtest_path, token: backtest.token) }.compact
    end

    def result_of(backtest)
      { return_percent: rounded(backtest.total_return_pct), largest_fall_percent: rounded(backtest.max_drawdown_pct),
        compared_with_holding: holding(backtest), started_with_usd: rounded(Arena::Backtest::STAKE),
        ended_with_usd: rounded(backtest.final_value), costs_paid_usd: rounded(backtest.fees_paid),
        trades_closed: backtest.closed_trades_count, trades_won: backtest.winning_trades_count }.compact
    end

    # Arena::Benchmark picks it: the S&P 500, gold, bitcoin, or the only asset that the strategy trades.
    def holding(backtest)
      return unless backtest.benchmark_return_pct

      { symbol: backtest.benchmark_symbol, return_percent: rounded(backtest.benchmark_return_pct),
        largest_fall_percent: rounded(backtest.benchmark_max_drawdown_pct) }.compact
    end
  end
end
