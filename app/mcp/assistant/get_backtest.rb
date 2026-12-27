# frozen_string_literal: true

module Assistant
  class GetBacktest < Tool
    include BacktestFacts

    tool_name "get_backtest"
    title "Read one backtest"
    description "One backtest in full: the result, each year, and next to it what holding the benchmark would have " \
                "made, or every asset on its list in equal parts, renewed each year, both without costs. Its verdict " \
                "says what the result is worth: pass it on, the parts against the strategy too."
    takes({ id: { type: "string", minLength: 1, maxLength: 40,
                  description: "As run_backtest and list_backtests give it" } }, required: ["id"])
    annotations(**READS)

    def answer(id:)
      token = clean(id)
      backtest = user.arena_backtests.find_by(token: token)
      raise NotFound, I18n.t("assistant.unknown_backtest", id: token) unless backtest

      backtest_in_full(backtest)
    end
  end
end
