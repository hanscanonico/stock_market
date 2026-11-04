# frozen_string_literal: true

class FunnelEventJob < ApplicationJob
  queue_as :default

  retry_on Funnel::CaptureService::RetryableError, wait: :polynomially_longer, attempts: 5

  def perform(event:, distinct_id:, properties:, timestamp:, uuid:)
    Funnel::CaptureService.call(event:, distinct_id:, properties:, timestamp:, uuid:)
  end
end
