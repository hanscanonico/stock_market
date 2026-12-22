# frozen_string_literal: true

module Arena
  # Queues each example that is missing, a week old or whose rules changed.
  class ExampleBacktestsJob < ApplicationJob
    queue_as :maintenance

    def perform
      Example.all.select(&:due?).each { |example| ExampleBacktestJob.perform_later(*example.key.values) }
    end
  end
end
