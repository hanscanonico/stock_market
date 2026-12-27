# frozen_string_literal: true

class WelcomeEmailsJob < ApplicationJob
  queue_as :notifications

  def perform
    User.where(welcome_emails_from: WelcomeEmail.last_day.days.ago.to_date..).find_each { |user| email(user) }
  end

  private

  def email(user)
    WelcomeEmails::DeliverService.call(user)
  rescue StandardError => e
    Rails.logger.error("WelcomeEmailsJob: user #{user.id} failed: #{e.message}")
    Sentry.capture_exception(e, extra: { user_id: user.id }) if Sentry.initialized?
  end
end
