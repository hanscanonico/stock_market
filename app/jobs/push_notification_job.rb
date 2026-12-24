# frozen_string_literal: true

# One device each, so that trying one again doesn't notify the others twice.
class PushNotificationJob < ApplicationJob
  PASSING_ERRORS = [WebPush::TooManyRequests, WebPush::PushServiceError, Timeout::Error, OpenSSL::SSL::SSLError,
                    SocketError, IOError, SystemCallError].freeze

  queue_as :notifications

  retry_on(*PASSING_ERRORS, wait: :polynomially_longer, attempts: 5)

  def perform(subscription, message) = subscription.deliver(message)
end
