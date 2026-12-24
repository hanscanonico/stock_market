# frozen_string_literal: true

module Arena
  class TradeMailer < ApplicationMailer
    helper :application, :arena, :arena_numbers

    def new_trades(user, trade_ids)
      @email = TradeEmail.build(trade_ids: trade_ids)
      return if @email.agents.empty? # deleted since the email was queued

      recurring_mail("arena_trades", user, subject: @email.subject)
    end
  end
end
