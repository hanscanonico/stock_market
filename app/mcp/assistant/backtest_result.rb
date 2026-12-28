# frozen_string_literal: true

module Assistant
  # A finished backtest as its page shows it: the figures, and the page's own sentences on what they are worth.
  class BacktestResult
    include Formatting

    def initialize(backtest)
      @backtest = backtest
      @page = Arena::BacktestPage.new(backtest: backtest, viewer: nil, ability: nil, paginate: nil)
    end

    def facts
      { verdict: helpers.arena_backtest_checks(page), result: result, compared_with_holding: holding,
        compared_with_equal_split: equal_split, compared_with_never_rebalancing: untouched, years: years,
        keep_in_mind: helpers.arena_backtest_caveats }.compact
    end

    private

    attr_reader :page

    def result
      { return_percent: rounded(page.total_return_pct), return_percent_a_year: rounded(page.annual_return_pct),
        largest_fall_percent: rounded(page.max_drawdown), started_with_usd: rounded(Arena::Backtest::STAKE),
        ended_with_usd: rounded(page.final_value), costs_paid_usd: rounded(page.fees_paid),
        buys_and_sells: page.trades_count, **closed_trades, rounds: (rounds unless page.continuous?) }.compact
    end

    def closed_trades
      record = page.trade_record or return {}
      averages = if record.enough?
                   { average_gain_percent: rounded(record.average_win_pct),
                     average_loss_percent: rounded(record.average_loss_pct) }
                 end
      { trades_closed: record.closed_trades_count, trades_won: record.winning_trades_count, **averages.to_h,
        days_invested_percent: rounded(record.days_invested_pct) }
    end

    def rounds
      { counted: page.rounds_count, won: (@backtest.winning_rounds_count if page.averages?),
        best_percent: rounded(page.best_round_pct), worst_percent: rounded(page.worst_round_pct),
        average_percent: rounded(page.average_round_pct) }.compact
    end

    # Arena::Benchmark picks it: the S&P 500, gold, bitcoin, or the only asset that the strategy trades.
    def holding
      return unless page.benchmark?

      { symbol: page.benchmark_symbol, return_percent: rounded(page.benchmark_return_pct),
        return_percent_a_year: rounded(page.benchmark_annual_return_pct),
        largest_fall_percent: rounded(page.benchmark_max_drawdown) }.compact
    end

    def equal_split
      return unless page.even_split?

      { assets: @backtest.even_split_size, return_percent: rounded(page.even_split_return_pct),
        return_percent_a_year: rounded(page.even_split_annual_return_pct),
        largest_fall_percent_by_weekly_values: equal_split_falls }.compact
    end

    def equal_split_falls
      falls = page.even_split_falls
      { equal_split: rounded(falls.split), strategy: rounded(falls.strategy) }
    end

    # The same mix, at the same costs.
    def untouched
      alone = page.untouched or return
      { return_percent: rounded(alone.return_pct), return_percent_a_year: rounded(alone.annual_return_pct),
        largest_fall_percent: rounded(alone.max_drawdown), ended_with_usd: rounded(alone.final_value) }.compact
    end

    # The first and the last one are rarely whole.
    def years
      page.years.map do |year|
        { year: year.year, from: (page.starts_on if page.starts_on.year == year.year),
          to: (page.ends_on if page.ends_on.year == year.year), return_percent: rounded(year.return_pct),
          holding_percent: rounded(year.benchmark_return_pct) }.compact
      end
    end
  end
end
