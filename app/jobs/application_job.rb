# frozen_string_literal: true

class ApplicationJob < ActiveJob::Base
  # Selective retry strategy instead of blanket disable
  # Retry transient errors with exponential backoff (max 3 attempts)
  retry_on ActiveRecord::Deadlocked, wait: :polynomially_longer, attempts: 3

  # Discard jobs when underlying records are no longer available
  discard_on ActiveJob::DeserializationError
  discard_on ActiveRecord::RecordNotFound
end
