# frozen_string_literal: true

module Arena
  # Queues each example, classic and book test that is missing, outdated or was changed, then the week's studies.
  class ExampleBacktestsJob < ApplicationJob
    queue_as :maintenance

    def perform
      due = [*Example.all, *Classic.all, *Book.all].select(&:due?)
      ActiveJob.perform_all_later(due.map { |example| ExampleBacktestJob.new(*example.key.values) })
      ActiveJob.perform_all_later(ExitLimitResult.due_examples.map { |test| ExitLimitStudyJob.new(*test.key.values) })
      ActiveJob.perform_all_later(SettingResult.due_examples.map { |test| SettingsStudyJob.new(*test.key.values) })
      ActiveJob.perform_all_later(StockResult.due_symbols.map { |symbol| StockStudyJob.new(symbol) })
    end
  end
end
