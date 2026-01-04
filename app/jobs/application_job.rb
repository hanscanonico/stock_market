# frozen_string_literal: true

class ApplicationJob < ActiveJob::Base
  # Disable automatic retries for all jobs
  sidekiq_options retry: false

  # Automatically retry jobs that encountered a deadlock
  # retry_on ActiveRecord::Deadlocked

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError
end
