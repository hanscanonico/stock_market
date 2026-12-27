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
      figures = { return_percent: backtest.total_return_pct, sp500_return_percent: backtest.benchmark_return_pct,
                  largest_fall_percent: backtest.max_drawdown_pct,
                  sp500_largest_fall_percent: backtest.benchmark_max_drawdown_pct,
                  started_with_usd: Arena::Backtest::STAKE, ended_with_usd: backtest.final_value,
                  costs_paid_usd: backtest.fees_paid }
      figures.transform_values { |figure| rounded(figure) }
             .merge(trades_closed: backtest.closed_trades_count, trades_won: backtest.winning_trades_count).compact
    end
  end
end
