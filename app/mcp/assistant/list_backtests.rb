# frozen_string_literal: true

module Assistant
  class ListBacktests < Tool
    include BacktestFacts

    MOST = 20

    tool_name "list_backtests"
    title "List the backtests"
    description "The user's backtests of trading strategies, newest first: which one is running, and each return " \
                "next to buying and holding. get_backtest has the rest."
    takes
    annotations(**READS)

    def answer
      backtests = user.arena_backtests.without_series.order(created_at: :desc)
      total = user.arena_backtests.count
      { total: total, note: note_beyond(MOST, total),
        backtests: backtests.first(MOST).map { |backtest| row(backtest) } }.compact
    end

    private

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
