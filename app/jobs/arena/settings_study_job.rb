# frozen_string_literal: true

module Arena
  # One replay at a time with everyone else's, after the users' runs, the examples and the stop-loss tests.
  class SettingsStudyJob < ApplicationJob
    queue_as :backtests
    queue_with_priority 30
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    def perform(key, symbol)
      example = SettingResult.due_examples.find { |due| due.key.values == [key, symbol] }
      SettingsStudyService.call(example: example) if example
    end
  end
end
