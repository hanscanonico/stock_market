# frozen_string_literal: true

# Devise's emails: to confirm an address, reset a password or unlock an account.
class AccountMailer < Devise::Mailer
  self.delivery_job = AccountEmailJob
end
