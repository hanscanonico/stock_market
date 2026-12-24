# frozen_string_literal: true

module Arena
  class ClaudeMailer < ApplicationMailer
    helper :application, :arena, :arena_numbers, :arena_results, :arena_stock_picks

    # Nothing if the user stopped the emails, or if a newer day of trades came in, since this one was queued.
    def moves(user, traded_on)
      @email = ClaudeEmail.build
      return unless user.claude_emails? && @email&.traded_on == traded_on

      recurring_mail("claude_trades", user, subject: @email.subject)
    end
  end
end
