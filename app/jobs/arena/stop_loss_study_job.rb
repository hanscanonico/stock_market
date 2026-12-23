# frozen_string_literal: true

module Arena
  # One replay at a time with everyone else's, after the users' runs and the examples.
  class StopLossStudyJob < ApplicationJob
    queue_as :backtests
    queue_with_priority 20
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    def perform(key, symbol)
      example = StopLossResult.due_examples.find { |due| due.key.values == [key, symbol] }
      StopLossStudyService.call(example: example) if example
    end
  end
end
