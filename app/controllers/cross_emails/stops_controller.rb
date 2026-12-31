# frozen_string_literal: true

module CrossEmails
  # A mail app's own button posts here with no session (RFC 8058).
  class StopsController < LinkController
    def show; end

    def create
      StopService.call(params[:token])
    end

    private

    def cross_email = @cross_email ||= CrossEmail.from_stop_token(params[:token])
    helper_method :cross_email

    def link_locale = cross_email&.locale
  end
end
