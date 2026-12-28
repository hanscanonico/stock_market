# frozen_string_literal: true

module Assistant
  class SaveBacktest < Tool
    include BacktestFacts

    tool_name "save_backtest"
    title "Save a backtest under a name"
    description "Puts one of the user's backtests at the top of their list, under a name that tells it apart. " \
                "Another name replaces it. The backtests without a name stay in the list too."
    takes({ id: BACKTEST_ID,
            name: { type: "string", minLength: 1, maxLength: Arena::Backtest::LONGEST_NAME, pattern: "\\S",
                    description: "In the user's own words if they gave some, such as Sectors, 3 best" } },
          required: %w[id name])
    annotations(**WRITES)

    def answer(id:, name:)
      backtest = backtest_with(id)
      refuse(backtest, because: :not_saved) unless backtest.keep_as(clean(name))

      { saved: facts_of_backtest(backtest), list: address_of(:arena_backtests_path) }
    end
  end
end
