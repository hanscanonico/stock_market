# frozen_string_literal: true

module RecurringEmails
  # Skips validations: an alert or an agent whose settings are no longer accepted must stop its emails too.
  class StopService
    include Callable

    def initialize(email)
      @kind = email.kind
      @user = email.user
    end

    def call
      case @kind
      when "indicator_alerts" then [@user.indicator_alerts, @user.price_alerts].each { switch(it, active: false) }
      when "saved_screeners" then switch(@user.saved_screeners, notify: false)
      when "arena_follows" then @user.arena_follows.destroy_all
      when "arena_trades" then switch(@user.arena_agents, email_trades: false)
      when "claude_trades" then @user.update_columns(claude_emails_through: nil)
      when "watchlist_moves" then @user.update_columns(watchlist_move_percent: nil)
      when "welcome" then @user.update_columns(welcome_emails_from: nil)
      end
    end

    private

    def switch(records, **off)
      records.find_each { |record| record.update_columns(**off, updated_at: Time.current) }
    end
  end
end
