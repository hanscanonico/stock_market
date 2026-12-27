# frozen_string_literal: true

module Assistant
  module BacktestFacts
    include StrategyTerms

    private

    def facts_of_backtest(backtest)
      { id: backtest.token, status: backtest.display_status, **strategy_of(backtest), from: backtest.starts_on,
        to: backtest.ends_on, rounds: backtest.horizon, asked_on: backtest.created_at.to_date }
    end

    def backtest_in_full(backtest)
      page = address_of(:arena_backtest_path, token: backtest.token)
      { **facts_of_backtest(backtest), page: page, **outcome_of(backtest) }
    end

    def outcome_of(backtest)
      case backtest.display_status
      when "succeeded" then BacktestResult.new(backtest).facts
      when "failed" then { note: I18n.t("arena.backtests.show.failed") }
      else { note: I18n.t("assistant.backtest_unfinished") }
      end
    end
  end
end
