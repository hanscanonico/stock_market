# frozen_string_literal: true

module Assistant
  # A finished backtest as its page shows it: the figures, and the page's own sentences on what they are worth.
  class BacktestResult
    def initialize(backtest)
      @backtest = backtest
      @page = Arena::BacktestPage.new(backtest: backtest, viewer: nil, ability: nil, paginate: nil)
    end

    def facts
      { verdict: verdict, result: result, compared_with_holding: holding, compared_with_equal_split: equal_split,
        years: years, keep_in_mind: I18n.t(%w[hypothetical assumptions], scope: "arena.backtests") }.compact
    end

    private

    attr_reader :page

    def verdict
      checks = [helpers.arena_backtest_verdict(page), helpers.arena_even_split_check(page)]
      checks << helpers.arena_late_starts(page.late_starts) if page.late_starts
      checks << helpers.arena_random_dates_check(page.random_dates) if page.random_dates
      [*checks, helpers.arena_skipped_trades(page)].compact
    end

    def result
      { return_percent: rounded(page.total_return_pct), return_percent_a_year: rounded(page.annual_return_pct),
        largest_fall_percent: rounded(page.max_drawdown), started_with_usd: rounded(Arena::Backtest::STAKE),
        ended_with_usd: rounded(page.final_value), costs_paid_usd: rounded(page.fees_paid), trades: page.trades_count,
        **closed_trades, rounds: (rounds unless page.continuous?) }.compact
    end

    def closed_trades
      record = page.trade_record or return {}
      averages = { average_gain_percent: record.average_win_pct, average_loss_percent: record.average_loss_pct }
      { trades_closed: record.closed_trades_count, trades_won: record.winning_trades_count,
        **(averages if record.enough?).to_h.transform_values { |value| rounded(value) },
        days_invested_percent: rounded(record.days_invested_pct) }
    end

    def rounds
      { counted: page.rounds_count, won: @backtest.winning_rounds_count, best_percent: rounded(page.best_round_pct),
        worst_percent: rounded(page.worst_round_pct), average_percent: rounded(page.average_round_pct) }.compact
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
        how: "every asset the strategy could buy, in equal parts, split again each year, at no cost" }.compact
    end

    def years
      page.years.map do |year|
        { year: year.year, return_percent: rounded(year.return_pct),
          holding_percent: rounded(year.benchmark_return_pct) }.compact
      end
    end

    def rounded(value) = value&.to_f&.round(2)
    def helpers = ApplicationController.helpers
  end
end
