# frozen_string_literal: true

module Arena
  # Fills the mix of the tests stored before it (docs/adr/0062-a-mix-that-fell-as-much.md), a few at a time: each batch
  # queues the next behind the members' tests waiting on the same thread, which its lower priority lets go first.
  class SameFallJob < ApplicationJob
    TESTS = 10
    SYMBOLS = 10

    queue_as :backtests
    queue_with_priority 40
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    # +after+ is where the last batch of the +stage+ stopped: a test's id, then a stock's symbol.
    def perform(stage = "tests", after = nil)
      stage == "tests" ? fill_tests(after.to_i) : fill_stock_results(after.to_s)
    end

    private

    def fill_tests(after_id)
      batch = Backtest.same_fall_due.where(id: (after_id + 1)..).order(:id).limit(TESTS)
                      .select(:id, :max_drawdown_pct, :benchmark).to_a
      batch.each do |test|
        test.update_columns(SameFall.new(fall_pct: test.max_drawdown_pct, benchmark: test.benchmark).columns)
      end
      batch.size < TESTS ? self.class.perform_later("stocks") : self.class.perform_later("tests", batch.last.id)
    end

    def fill_stock_results(after_symbol)
      due = StockResult.same_fall_due
      symbols = due.where(StockResult.arel_table[:example_symbol].gt(after_symbol))
                   .distinct.order(:example_symbol).limit(SYMBOLS).pluck(:example_symbol)
      return if symbols.empty?

      due.where(example_symbol: symbols).group_by { |result| [result.starts_on, result.data_through] }
         .each { |(starts_on, data_through), results| fill_study(starts_on..data_through, results) }
      self.class.perform_later("stocks", symbols.last)
    end

    # The days the study's replays traded on, then each stock's holding over them.
    def fill_study(window, results)
      days = Replay::Market.trading_days(window).pluck(:date)
      results.group_by(&:example_symbol).each do |symbol, own|
        held = Benchmark.series(days, symbol: symbol)
        held_fall = EquityCurve.max_drawdown_pct(held).to_d
        own.each do |result|
          # A holding that no longer matches the stored one waits for the weekly renewal.
          next unless (held_fall - result.holding_max_drawdown_pct).abs < 0.005

          result.update_columns(SameFall.new(fall_pct: result.max_drawdown_pct, benchmark: held).columns)
        end
      end
    end
  end
end
