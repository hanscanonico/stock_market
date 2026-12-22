# frozen_string_literal: true

module Arena
  # Shares BacktestJob's lane and its limit of one replay at a time, and lets users' runs go first.
  class ExampleBacktestJob < ApplicationJob
    queue_as :backtests
    queue_with_priority 10
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    def perform(key)
      template = RuleTemplate.find(key)
      ExampleBacktestService.call(template: template) if template && ExampleBacktestService.due?(template)
    end
  end
end
