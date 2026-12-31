# frozen_string_literal: true

class LetterDeliveryJob < ApplicationJob
  queue_as :notifications

  retry_on Letters::DeliveryService::MailServerUnavailable, wait: :polynomially_longer,
                                                            attempts: EmailDeliveryJob::MAX_ATTEMPTS

  def perform(letter_id, kind) = Letters::DeliveryService.call(letter_id, kind)
end
