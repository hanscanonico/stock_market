# frozen_string_literal: true

module CrossEmails
  class ConfirmService
    include Callable

    def initialize(cross_email)
      @cross_email = cross_email
    end

    def call
      @cross_email.with_lock do
        next if @cross_email.confirmed_at

        @cross_email.update!(confirmed_at: Time.current)
        CrossEmailTally.record("confirmed")
      end
    end
  end
end
