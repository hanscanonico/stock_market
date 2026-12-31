# frozen_string_literal: true

require "net/smtp"

# Sends the emails of deliver_later, again for over an hour while the mail server can't be reached or turns them away.
class EmailDeliveryJob < ActionMailer::MailDeliveryJob
  queue_as :notifications

  # A 4xx answer comes under several classes, by the command it answers. A 5xx is for good: it stays a failed job.
  module RefusedForNow
    def self.===(error) = error.is_a?(Net::SMTPError) && error.response&.status.to_s.start_with?("4")
  end

  PASSING_ERRORS = [RefusedForNow, Net::SMTPServerBusy, Timeout::Error, OpenSSL::SSL::SSLError, SocketError, IOError,
                    SystemCallError].freeze
  MAX_ATTEMPTS = 8

  retry_on(*PASSING_ERRORS, wait: :polynomially_longer, attempts: MAX_ATTEMPTS)
  # The account, or what the email was about, is gone.
  discard_on ActiveJob::DeserializationError

  # A sender's own key outlives a second job for the same email.
  def perform(*, params: nil, **) = super(*, params: params.to_h.reverse_merge(delivery_id: job_id), **)
end
