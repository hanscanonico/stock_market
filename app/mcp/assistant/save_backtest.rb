# frozen_string_literal: true

module Assistant
  class SaveBacktest < Tool
    include BacktestFacts

    tool_name "save_backtest"
    title "Save a backtest under a name"
    description "Saves one of the user's backtests under a name that tells it apart: it then comes first on the page " \
                "that lists them, and in list_backtests with saved_only. Another name replaces it. Those without a " \
                "name are kept too."
    takes({ id: BACKTEST_ID,
            name: { type: "string", maxLength: Arena::Backtest::LONGEST_NAME, pattern: "\\S",
                    description: "In the user's own words if they gave some, such as Sectors, 3 best" } },
          required: %w[id name])
    annotations(**WRITES)

    def answer(id:, name:)
      backtest = backtest_with(id, among: user.arena_backtests.without_series)
      refuse(backtest, because: :not_saved) unless backtest.update(name: clean(name))

      { saved: facts_of_backtest(backtest), list: address_of(:arena_backtests_path) }
    end
  end
end
