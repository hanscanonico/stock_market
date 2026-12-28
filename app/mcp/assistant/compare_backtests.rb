# frozen_string_literal: true

module Assistant
  class CompareBacktests < Tool
    include BacktestFacts

    tool_name "compare_backtests"
    title "Compare backtests"
    description "Two to five of the user's finished backtests over the days they all cover, each counted from the " \
                "same amount on the first of those days, the best first, and the benchmark held next to them. Two " \
                "returns from list_backtests say nothing about which did better unless their dates are the same."
    takes({ ids: { type: "array", items: BACKTEST_ID, uniqueItems: true,
                   minItems: 2, maxItems: Arena::SideBySide::MOST } }, required: ["ids"])
    annotations(**READS)

    def answer(ids:)
      together = Arena::SideBySide.new(ids.map { |id| finished(id) })
      raise Refusal, I18n.t("arena.backtests.compare.no_shared_day") unless together.shared?

      { from: together.starts_on, to: together.ends_on, each_starts_with_usd: rounded(Arena::Backtest::STAKE),
        backtests: together.rows.select(&:backtest).map { |row| facts_of_row(row) }, holding: holding(together),
        keep_in_mind: [I18n.t("arena.backtests.compare.note"), *helpers.arena_backtest_caveats] }.compact
    end

    private

    def finished(id)
      backtest = backtest_with(id, among: user.arena_backtests.without_series.select(:equity, :benchmark))
      return backtest if backtest.status_succeeded?

      raise Refusal, "#{backtest.token}: #{outcome_of(backtest).fetch(:note)}"
    end

    def facts_of_row(row)
      { **facts_of_backtest(row.backtest).slice(:id, :name, :strategy, :does), **figures(row),
        trading_costs_counted: !row.backtest.frictionless? }
    end

    def holding(together)
      { symbol: together.held_symbol, **figures(together.held), trading_costs_counted: false } if together.held
    end

    def figures(row)
      { ended_with_usd: rounded(row.value), return_percent: rounded(row.return_pct),
        return_percent_a_year: rounded(row.annual_return_pct), largest_fall_percent: rounded(row.max_drawdown) }.compact
    end
  end
end
