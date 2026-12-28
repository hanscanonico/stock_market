# frozen_string_literal: true

# A visitor's browser reports its errors where the server does: config/initializers/sentry.rb decides.
module SentrySettings
  def self.browser_dsn = (server.dsn.to_s if server&.sending_to_dsn_allowed?)
  def self.browser_host = (URI(browser_dsn).origin if browser_dsn)
  def self.release = server.release

  def self.server = Sentry.get_current_client&.configuration
  private_class_method :server
end
