# frozen_string_literal: true

module Arena
  # Shares BacktestJob's lane and its limit of one replay at a time.
  class ExampleBacktestJob < ApplicationJob
    queue_as :backtests
    limits_concurrency key: "arena_backtests", group: "Arena::BacktestJob", duration: 2.hours

    def perform(key)
      template = RuleTemplate.find(key)
      ExampleBacktestService.call(template: template) if template
    end
  end
end
