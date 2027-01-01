# frozen_string_literal: true

module Arena
  # Shares BacktestJob's lane and its limit of one replay at a time, and lets users' runs go first.
  class ExampleBacktestJob < ApplicationJob
    queue_as :backtests
    queue_with_priority 10
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    def perform(key, symbol = nil)
      example = Example.find(key, symbol) || Classic.find(key) || Book.find(key)
      return unless example&.due?

      ExampleBacktestService.call(example: example)
      # Its page reads every book's long series, so it is worked out here rather than for a visitor.
      SinceTheBookPage.build if example.is_a?(Book)
    end
  end
end
