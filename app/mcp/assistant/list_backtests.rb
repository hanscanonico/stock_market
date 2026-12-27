# frozen_string_literal: true

module Assistant
  class ListBacktests < Tool
    include BacktestFacts

    MOST = 20

    tool_name "list_backtests"
    title "Read the backtests"
    description "The user's backtests of trading strategies, newest first: which one is running, and the results " \
                "next to holding the S&P 500. Past results say nothing of the next ones."
    takes
    annotations(**READS)

    def answer
      backtests = user.arena_backtests.without_series.order(created_at: :desc)
      total = user.arena_backtests.count
      { total: total, note: note_beyond(MOST, total),
        backtests: backtests.first(MOST).map { |backtest| facts_of_backtest(backtest) } }.compact
    end
  end
end
