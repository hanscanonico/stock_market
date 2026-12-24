# frozen_string_literal: true

# Sends the emails of deliver_later, again for over an hour while the mail server can't be reached or turns them away.
class EmailDeliveryJob < ActionMailer::MailDeliveryJob
  queue_as :notifications

  # An address or a sender refused for good (Net::SMTPFatalError) stays a failed job.
  PASSING_ERRORS = [Net::SMTPServerBusy, Net::OpenTimeout, Net::ReadTimeout, OpenSSL::SSL::SSLError, SocketError,
                    IOError, SystemCallError].freeze
  MAX_ATTEMPTS = 8

  retry_on(*PASSING_ERRORS, wait: :polynomially_longer, attempts: MAX_ATTEMPTS)
  # The account, or what the email was about, is gone.
  discard_on ActiveJob::DeserializationError

  def perform(*, params: nil, **) = super(*, params: params.to_h.merge(delivery_id: job_id), **)
end
