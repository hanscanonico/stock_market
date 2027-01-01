# frozen_string_literal: true

module Assistant
  class GetBacktest < Tool
    include BacktestFacts
    include Charted

    tool_name "get_backtest"
    title "Read one backtest"
    description "One backtest in full: the result, each year, and next to it what holding the benchmark would have " \
                "made, or every asset on its list in equal parts, renewed each year, both without costs. Its " \
                "verdict, and versions_tried when the user tried others, say what the result is worth: pass them " \
                "on, the parts against the strategy too. A test that made less than holding and fell less is set " \
                "beside the mix of the benchmark and cash that fell as much, in a share picked afterwards."
    takes({ id: BACKTEST_ID }, required: ["id"])
    annotations(**READS)

    def answer(id:)
      backtest = backtest_with(id)
      facts = backtest_in_full(backtest)
      draw_curve(backtest, facts[:page]) if backtest.status_succeeded?
      facts
    end

    private

    def draw_curve(backtest, page)
      draw(Arena::BacktestPage.for_example(backtest),
           title: backtest.name || backtest.strategy_label, about: helpers.arena_backtest_line(backtest),
           note: I18n.t("arena.backtests.show.shared_note"), page: page)
    end
  end
end
