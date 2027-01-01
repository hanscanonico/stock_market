# frozen_string_literal: true

module MemberPagesHelper
  def member_pages
    [[t("watchlist.title"), watchlist_path],
     [t("alerts.index.title"), indicator_alerts_path],
     [t("saved_screeners.index.title"), saved_screeners_path],
     [t("arena.agents.index.title"), arena_agents_path],
     [t("arena.backtests.index.title"), arena_backtests_path]]
  end

  def email_pages
    pages = { alerts: [t("alerts.index.title"), indicator_alerts_path] }
    if Entitlement.notify_saved_screener?(current_user)
      pages[:searches] = [t("saved_screeners.index.title"), saved_screeners_path]
    end
    if Entitlement.email_arena_trades?(current_user) && current_user.arena_agents.exists?
      pages[:agents] = [t("arena.agents.index.title"), arena_agents_path]
    end
    pages.map { |kind, (title, address)| [title, address, t("account.emails.#{kind}")] }
  end

  def first_steps
    [[t("assets.first_steps.strategy"), t("assets.first_steps.strategy_text"), new_arena_backtest_path],
     [t("assets.first_steps.alert"), t("assets.first_steps.alert_text"), indicator_alerts_path],
     [t("assets.first_steps.screen"), t("assets.first_steps.screen_text"), screeners_path],
     [t("assets.first_steps.watchlist"), t("assets.first_steps.watchlist_text"), watchlist_path]]
  end
end
