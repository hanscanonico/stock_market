# frozen_string_literal: true

module CrossEmails
  # A mail server's refusal can quote the address it refused: only its code goes on to the logs and Sentry.
  module HiddenAddress
    def self.refusal(error)
      status = error.response&.status
      error.class.new(status && Net::SMTP::Response.new(status, ""), message: "SMTP #{status || 'refusal'}")
    end
  end
end
