# frozen_string_literal: true

# EmailDeliveryJob, with a refusal stripped of the address it may quote (ADR 0047).
class CrossEmailDeliveryJob < EmailDeliveryJob
  queue_as :notifications

  def perform(...)
    super
  rescue Net::SMTPError => e
    raise CrossEmails::HiddenAddress.refusal(e), cause: nil
  end
end
