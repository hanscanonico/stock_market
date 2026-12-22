# frozen_string_literal: true

module Arena
  # Queues each example that is missing, outdated or whose rules changed.
  class ExampleBacktestsJob < ApplicationJob
    queue_as :maintenance

    def perform
      due = Example.all.select(&:due?)
      ActiveJob.perform_all_later(due.map { |example| ExampleBacktestJob.new(*example.key.values) })
    end
  end
end
