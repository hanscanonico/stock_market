# frozen_string_literal: true

module Arena
  # One replay at a time with everyone else's, after all of them.
  class StockStudyJob < ApplicationJob
    queue_as :backtests
    queue_with_priority 40
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    def perform(symbol)
      StockStudyService.call(symbol: symbol) if StockResult.due_symbols.include?(symbol)
    end
  end
end
