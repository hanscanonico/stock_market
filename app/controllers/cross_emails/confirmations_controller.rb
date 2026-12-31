# frozen_string_literal: true

module CrossEmails
  class ConfirmationsController < LinkController
    def show; end

    def create
      ConfirmService.call(cross_email) if cross_email
    end

    private

    def cross_email = @cross_email ||= CrossEmail.from_confirmation_token(params[:token])
    helper_method :cross_email

    def link_locale = cross_email&.locale
  end
end
