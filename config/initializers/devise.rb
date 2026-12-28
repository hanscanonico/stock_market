# frozen_string_literal: true

Devise.setup do |config|
  config.mailer_sender = 'VantageLedger <noreply@vantage-ledger.com>'
  config.parent_mailer = "ApplicationMailer"
  config.mailer = "AccountMailer"

  require 'devise/orm/active_record'

  config.case_insensitive_keys = [:email]
  config.strip_whitespace_keys = [:email]
  config.skip_session_storage = [:http_auth]
  config.stretches = Rails.env.test? ? 1 : 12

  config.reconfirmable = true
  config.send_email_changed_notification = true
  config.send_password_change_notification = true
  config.expire_all_remember_me_on_sign_out = false # done by Users::SessionsController: this acts on expired sessions too
  config.remember_for = 3.months # since the last visit, and said on the privacy page
  config.extend_remember_period = false # done by remembered_visits.rb
  config.password_length = 6..128
  config.email_regexp = /\A[^@\s]+@[^@\s]+\z/
  config.timeout_in = 2.hours

  config.lock_strategy = :failed_attempts
  config.unlock_strategy = :both
  config.maximum_attempts = 10
  config.unlock_in = 1.hour
  config.last_attempt_warning = true

  config.reset_password_within = 6.hours
  config.sign_out_via = :delete

  config.responder.error_status = :unprocessable_content
  config.responder.redirect_status = :see_other

  # Without credentials the provider stays unregistered and google_sign_in_enabled? hides the buttons.
  google_client_id = ENV["GOOGLE_CLIENT_ID"].presence || ("test-client-id" if Rails.env.test?)
  if google_client_id
    config.omniauth :google_oauth2, google_client_id, ENV["GOOGLE_CLIENT_SECRET"], scope: "email", prompt: "select_account"
  end
end
