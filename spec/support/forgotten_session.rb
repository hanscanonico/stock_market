# frozen_string_literal: true

module ForgottenSession
  # An answer still on its way would bring the cookie back.
  def forget_session
    page.server.wait_for_pending_requests
    page.driver.browser.manage.delete_cookie(Rails.application.config.session_options[:key])
  end
end

RSpec.configure { |config| config.include ForgottenSession, type: :system }
