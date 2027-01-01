# frozen_string_literal: true

module Arena
  # Once, after the deploy that stored a mix with each test (docs/adr/0062-a-mix-that-fell-as-much.md): one test at a
  # time, after everyone's runs, and a run again finds only what is left.
  class SameFallJob < ApplicationJob
    queue_as :backtests
    queue_with_priority 40
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    def perform
      Backtest.same_fall_due.select(:id, :max_drawdown_pct, :benchmark).find_each(batch_size: 10) do |test|
        test.update_columns(SameFall.new(fall_pct: test.max_drawdown_pct, benchmark: test.benchmark).columns)
      end
      StockResult.same_fall_due.group(:starts_on, :data_through).pluck(:starts_on, :data_through).each do |days|
        fill_stock_results(*days)
      end
    end

    private

    # The days the study's replays traded on, then each stock's holding over them.
    def fill_stock_results(starts_on, data_through)
      days = Replay::Market.trading_days(starts_on..data_through).pluck(:date)
      due = StockResult.same_fall_due.where(starts_on: starts_on, data_through: data_through)
      due.group_by(&:example_symbol).each do |symbol, results|
        held = Benchmark.series(days, symbol: symbol)
        held_fall = EquityCurve.max_drawdown_pct(held).to_d
        results.each do |result|
          # A holding that no longer matches the stored one waits for the weekly renewal.
          next unless (held_fall - result.holding_max_drawdown_pct).abs < 0.005

          result.update_columns(SameFall.new(fall_pct: result.max_drawdown_pct, benchmark: held).columns)
        end
      end
    end
  end
end
