# frozen_string_literal: true

module Arena
  # Queues each example that is missing, outdated or whose rules changed, then the week's stop-loss tests.
  class ExampleBacktestsJob < ApplicationJob
    queue_as :maintenance

    def perform
      due = Example.all.select(&:due?)
      ActiveJob.perform_all_later(due.map { |example| ExampleBacktestJob.new(*example.key.values) })
      ActiveJob.perform_all_later(StopLossResult.due_examples.map { |test| StopLossStudyJob.new(*test.key.values) })
    end
  end
end
