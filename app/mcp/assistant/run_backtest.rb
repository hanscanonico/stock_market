# frozen_string_literal: true

module Assistant
  class RunBacktest < Tool
    include Condition
    include BacktestFacts
    include Dates

    tool_name "run_backtest"
    title "Start a backtest"
    description "Starts a test of a trading strategy on past daily prices, costs included. It takes from seconds to " \
                "a few minutes: list_backtests has the result. One runs at a time."
    takes({ strategy: STRATEGY, settings: SETTINGS,
            from: { **DATE, description: "Ten years ago unless given" },
            to: { **DATE, description: "The newest close unless given" },
            rounds: { type: "string", enum: Arena::Agent::ALL_HORIZONS,
                      description: "continuous, unless given: it never starts over. Otherwise it sells everything " \
                                   "and starts over at the end of each round of this length." } },
          required: ["strategy"])
    annotations(**WRITES)

    def answer(strategy:, settings: {}, from: nil, to: nil, rounds: Arena::Agent::CONTINUOUS)
      params = { **strategy_params(strategy, settings), horizon: rounds }
      params[:starts_on] = from ? date(from).iso8601 : usual_start(params)
      params[:ends_on] = date(to).iso8601 if to
      backtest = Arena::BacktestCreationService.call(user: user, params: params)
      refuse(backtest) unless backtest.persisted?

      { backtest: backtest.previously_new_record? ? "started" : "already asked for", **facts_of_backtest(backtest) }
    end

    private

    # As the form on the site fills it in: ten years, or since the strategy has enough prices.
    def usual_start(params) = Arena::BacktestForm.build(params: params, viewer: user).starts_on

    def refuse(backtest)
      raise Refusal, over_the_limit if backtest.errors.of_kind?(:base, :daily_limit)

      raise Refusal, I18n.t("assistant.no_backtest", reason: backtest.errors.full_messages.to_sentence)
    end

    def over_the_limit
      I18n.t("assistant.limits.backtests", limit: Entitlement.daily_backtest_limit(user), url: pricing_url)
    end
  end
end
