# frozen_string_literal: true

module Assistant
  module BacktestFacts
    include StrategyTerms

    BACKTEST_ID = { type: "string", minLength: 1, maxLength: 40,
                    description: "As run_backtest and list_backtests give it" }.freeze

    private

    def backtest_with(id, among: user.arena_backtests)
      token = clean(id)
      among.find_by(token: token) || raise(NotFound, I18n.t("assistant.unknown_backtest", id: token))
    end

    def facts_of_backtest(backtest)
      { id: backtest.token, name: backtest.name, status: backtest.display_status, **strategy_of(backtest),
        from: backtest.starts_on, to: backtest.ends_on, rounds: backtest.horizon,
        asked_on: backtest.created_at.to_date }.compact
    end

    def backtest_in_full(backtest)
      page = address_of(:arena_backtest_path, token: backtest.token)
      changed = SettingsCheckResult.of(backtest)&.facts
      tried = versions_tried(backtest.versions)
      kept = helpers.arena_kept_years_line(Arena::KeptYears.of(backtest), owner: true)
      { **facts_of_backtest(backtest), page: page, **outcome_of(backtest), versions_tried: tried,
                                       years_kept_for_the_end: kept, with_one_number_changed: changed }.compact
    end

    # The assistant acts for the test's author, who may have had it try many.
    def versions_tried(versions) = helpers.arena_versions_line(versions, owner: true)

    def outcome_of(backtest)
      case backtest.display_status
      when "succeeded" then BacktestResult.new(backtest).facts
      when "failed" then { note: I18n.t("arena.backtests.show.failed") }
      else { note: I18n.t("assistant.backtest_unfinished") }
      end
    end
  end
end
