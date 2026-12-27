# frozen_string_literal: true

module UnsubscriptionsHelper
  def recurring_email_page_path(kind)
    case kind
    when "indicator_alerts" then indicator_alerts_path
    when "saved_screeners" then saved_screeners_path
    when "arena_follows" then arena_examples_path
    when "arena_trades" then arena_agents_path
    when "claude_trades" then arena_stock_picks_path
    when "watchlist_moves" then watchlist_path
    when "welcome" then root_path
    end
  end
end
