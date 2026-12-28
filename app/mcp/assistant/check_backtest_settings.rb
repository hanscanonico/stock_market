# frozen_string_literal: true

module Assistant
  class CheckBacktestSettings < Tool
    include BacktestFacts

    tool_name "check_backtest_settings"
    title "Check the settings of a backtest"
    description "Tells whether a result was luck: runs one of the user's finished backtests again, each time with " \
                "one number of its rules a little different. For rules and rotations, with Pro. It takes minutes: " \
                "get_backtest then has the result, under with_one_number_changed."
    takes({ id: BACKTEST_ID }, required: ["id"])
    annotations(**WRITES)

    def answer(id:)
      backtest = backtest_with(id, among: user.arena_backtests.without_series)
      raise Refusal, outcome_of(backtest).fetch(:note) unless backtest.status_succeeded?

      check = SettingsCheckResult.of(backtest) || raise(Refusal, I18n.t("assistant.no_number_to_change"))
      { id: backtest.token, with_one_number_changed: check.facts || start(backtest, check) }
    end

    private

    def start(backtest, check)
      raise Refusal, check.too_long if check.too_long
      raise Refusal, I18n.t("assistant.check_takes_pro", url: pricing_url) unless check.allowed?

      started = Arena::SettingsCheckStartService.call(backtest: backtest)
      raise Refusal, I18n.t("assistant.other_check_running") unless started

      SettingsCheckResult.of(backtest).facts
    end
  end
end
