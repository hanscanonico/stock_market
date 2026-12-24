# frozen_string_literal: true

# Stops a kind of email from the email itself. Opening the link only asks, since mail filters open links too.
# A mail app's own button posts here with no session (RFC 8058): the token is what allows it.
class UnsubscriptionsController < ApplicationController
  skip_forgery_protection only: :create

  before_action :require_email

  def show; end

  def create
    RecurringEmails::StopService.call(@email)
  end

  private

  def require_email
    @email = recurring_email or raise ActiveRecord::RecordNotFound
  end

  def recurring_email
    @recurring_email ||= RecurringEmail.find(params.expect(:kind), params.expect(:token))
  end

  def request_locale = recurring_email&.user&.locale || super

  # Mail services post with any user agent.
  def page_preview? = request.post? || super
end
