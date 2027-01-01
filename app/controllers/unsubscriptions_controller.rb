# frozen_string_literal: true

# Opening the link only asks, since mail filters open links too. A mail app's own button posts here with no session
# (RFC 8058): the token is what allows it, so the layout sends the address to no analytics tool.
class UnsubscriptionsController < ApplicationController
  layout "private_link"
  skip_forgery_protection only: :create

  before_action :require_email

  def show; end

  def create
    RecurringEmails::StopService.call(@email)
  end

  private

  # Whatever the address it was reached at.
  def private_link? = true

  def require_email
    @email = recurring_email or raise ActiveRecord::RecordNotFound
  end

  def recurring_email
    @recurring_email ||= RecurringEmail.find(params.expect(:kind), params.expect(:token))
  end

  def request_locale = recurring_email&.user&.locale || super

  # Any browser can stop an email, and mail services post with any user agent.
  def page_preview? = true
end
