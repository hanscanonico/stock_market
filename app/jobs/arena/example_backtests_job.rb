# frozen_string_literal: true

module Arena
  # Queues each example that is missing, a week old or whose rules changed, as a job of its own so that a user's
  # run can go in between.
  class ExampleBacktestsJob < ApplicationJob
    queue_as :maintenance

    def perform
      due = RuleTemplate.all.select { |template| ExampleBacktestService.due?(template) }
      due.each { |template| ExampleBacktestJob.perform_later(template.key) }
    end
  end
end
