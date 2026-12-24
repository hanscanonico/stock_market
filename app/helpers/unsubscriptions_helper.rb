# frozen_string_literal: true

module UnsubscriptionsHelper
  # Where the emails can be switched on again.
  def recurring_email_settings_path(kind)
    case kind
    when "indicator_alerts" then indicator_alerts_path
    when "saved_screeners" then saved_screeners_path
    when "arena_follows" then indicator_alerts_path(anchor: "follows")
    when "arena_trades" then arena_agents_path
    when "claude_trades" then arena_stock_picks_path
    end
  end
end
