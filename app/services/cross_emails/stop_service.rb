# frozen_string_literal: true

module CrossEmails
  # Nothing is left of the address. An unknown or used token stops nothing and says the same.
  class StopService
    include Callable

    def initialize(token)
      @token = token
    end

    def call
      CrossEmail.transaction do
        cross_email = CrossEmail.lock.from_stop_token(@token)
        next unless cross_email

        cross_email.destroy!
        CrossEmailTally.record("stopped")
      end
    end
  end
end
