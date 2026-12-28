# frozen_string_literal: true

module Assistant
  class ListBacktests < Tool
    include BacktestFacts

    MOST = 20

    tool_name "list_backtests"
    title "List the backtests"
    description "The user's backtests of trading strategies, newest first: which one is running, and each return " \
                "next to buying and holding. One with a name was saved under it. get_backtest has the rest."
    takes({ saved_only: { type: "boolean", description: "Only those saved under a name" } })
    annotations(**READS)

    def answer(saved_only: false)
      backtests = user.arena_backtests.without_series.order(created_at: :desc)
      backtests = backtests.saved if saved_only
      total = backtests.count(:all)
      shown = backtests.first(MOST)
      { total: total, note: [note_beyond(MOST, total), note_on_dates(shown)].compact.join(" ").presence,
        backtests: shown.map { |backtest| row(backtest) } }.compact
    end

    private

    # An assistant ranks the returns that it reads side by side.
    def note_on_dates(backtests)
      dates = backtests.select(&:status_succeeded?).map { |backtest| [backtest.starts_on, backtest.data_through] }
      I18n.t("assistant.other_dates") if dates.uniq.many?
    end

    def row(backtest)
      { **facts_of_backtest(backtest), return_percent: rounded(backtest.total_return_pct), **held(backtest) }.compact
    end

    def held(backtest)
      return {} unless backtest.benchmark_return_pct

      { compared_with_holding: { symbol: backtest.benchmark_symbol,
                                 return_percent: rounded(backtest.benchmark_return_pct) } }
    end
  end
end
