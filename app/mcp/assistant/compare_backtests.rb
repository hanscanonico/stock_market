# frozen_string_literal: true

module Assistant
  class CompareBacktests < Tool
    include BacktestFacts
    include Charted

    tool_name "compare_backtests"
    title "Compare backtests"
    description "Two to five of the user's finished backtests over the days they all cover, each counted from the " \
                "same amount on the first of those days, the best first, and the benchmark held next to them. Two " \
                "returns from list_backtests say nothing about which did better unless their dates are the same. " \
                "versions_tried, when the user tried others on the same assets, says what a lead is worth. " \
                "compared_with_a_mix_that_fell_as_much, as get_backtest gives it, covers each test's own days."
    takes({ ids: { type: "array", items: BACKTEST_ID, uniqueItems: true,
                   minItems: 2, maxItems: Arena::SideBySide::MOST } }, required: ["ids"])
    annotations(**READS)

    def answer(ids:)
      tests = ids.map { |id| finished(id) }
      together = Arena::SideBySide.new(tests)
      raise Refusal, I18n.t("arena.backtests.compare.missing.shared_days") unless together.shared?

      draw(together, title: I18n.t("assistant.chart.together"), note: I18n.t("arena.backtests.show.shared_note"),
                     page: page_of(tests))
      { from: together.starts_on, to: together.ends_on, each_starts_with_usd: rounded(Arena::Backtest::STAKE),
        backtests: rows_of(together, Arena::Versions.of_all(tests)), holding: holding(together),
        keep_in_mind: [I18n.t("arena.backtests.compare.note"), *helpers.arena_backtest_caveats] }.compact
    end

    private

    def finished(id)
      backtest = backtest_with(id, among: user.arena_backtests.without_series.select(:equity, :benchmark))
      return backtest if backtest.status_succeeded?

      raise Refusal, "#{backtest.token}: #{outcome_of(backtest).fetch(:note)}"
    end

    # The site compares those that have a name.
    def page_of(tests)
      return address_of(:arena_backtests_path) unless tests.all?(&:name)

      address_of(:compare_arena_backtests_path, tests: tests.map(&:token))
    end

    def rows_of(together, versions)
      together.rows.select(&:backtest).map do |row|
        backtest = row.backtest
        { **facts_of_backtest(backtest).slice(:id, :name, :strategy, :does), **figures_of(row),
          trading_costs: !backtest.frictionless?, versions_tried: versions_tried(versions[backtest.id]),
          compared_with_a_mix_that_fell_as_much: BacktestResult.new(backtest).same_fall }.compact
      end
    end

    def holding(together)
      { symbol: together.held_symbol, **figures_of(together.held), trading_costs: false } if together.held
    end
  end
end
