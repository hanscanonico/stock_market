# frozen_string_literal: true

module Assistant
  class RunBacktest < Tool
    include BacktestFacts
    include Dates

    tool_name "run_backtest"
    title "Start a backtest"
    description "Starts a test of a trading strategy on past daily prices, costs included. It takes from seconds to " \
                "a few minutes: get_backtest has the result. One runs at a time."
    takes({ strategy: STRATEGY, settings: SETTINGS,
            from: { **DATE, description: "Unless given, ten years before the end or as far back as the strategy can" },
            to: { **DATE, description: "The newest close unless given" },
            rounds: { type: "string", enum: Arena::Agent::ALL_HORIZONS,
                      description: "continuous, unless given: it never starts over. Otherwise it picks again from " \
                                   "scratch in rounds of this length, and the result adds them all up." } },
          required: ["strategy"])
    annotations(**WRITES)

    def answer(strategy:, settings: {}, from: nil, to: nil, rounds: Arena::Agent::CONTINUOUS)
      params = { **strategy_params(strategy, settings), horizon: rounds }
      params[:starts_on] = date(from).iso8601 if from
      params[:ends_on] = date(to).iso8601 if to
      backtest = Arena::BacktestCreationService.call(user: user, params: params)
      refuse(backtest, because: :no_backtest) unless backtest.persisted?

      asked = backtest.previously_new_record? ? "started" : "already asked for"
      { backtest: asked, **backtest_in_full(backtest.reload) } # an earlier run comes without its series
    end
  end
end
