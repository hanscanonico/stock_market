# frozen_string_literal: true

module Arena
  class ClaudeEmailsJob < ApplicationJob
    queue_as :notifications

    def perform
      traded_on = StockPicksPage.new.traded_on or return

      User.where(claude_emails_through: ...traded_on).find_each { |user| email(user, traded_on) }
    end

    private

    def email(user, traded_on)
      ClaudeMailer.moves(user, traded_on).deliver_later if claim(user, traded_on)
    rescue StandardError => e
      Rails.logger.error("Arena::ClaudeEmailsJob: user #{user.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { user_id: user.id }) if Sentry.initialized?
    end

    # Under the row's lock, so that two runs can't both send it.
    def claim(user, traded_on)
      user.with_lock do
        next false unless user.claude_emails? && user.claude_emails_through < traded_on

        user.update_column(:claude_emails_through, traded_on)
      end
    end
  end
end
