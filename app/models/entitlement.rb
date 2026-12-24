# frozen_string_literal: true

# Every plan rule, stated once (docs/adr/0014-entitlement.md). A nil limit means unlimited.
module Entitlement
  FREE_ACTIVE_ALERTS = 1
  FREE_SAVED_SCREENERS = 1
  PRO_SAVED_SCREENERS = 10
  FREE_DAILY_SCREENER_SCANS = 5
  FREE_ARENA_AGENTS = 1
  PRO_ARENA_AGENTS = 10
  FREE_ARENA_FOLLOWS = 1
  FREE_DAILY_BACKTESTS = 3
  PRO_DAILY_BACKTESTS = 20
  GUEST_DAILY_SIMULATIONS = 5
  GUEST_SIMULATION_QUICK_SELECT_SPAN = 1.year

  module_function

  def active_alert_limit(user)
    pro?(user) ? nil : FREE_ACTIVE_ALERTS
  end

  def saved_screener_limit(user)
    pro?(user) ? PRO_SAVED_SCREENERS : FREE_SAVED_SCREENERS
  end

  def daily_screener_scan_limit(user)
    pro?(user) ? nil : FREE_DAILY_SCREENER_SCANS
  end

  def daily_simulation_limit(user)
    user ? nil : GUEST_DAILY_SIMULATIONS
  end

  def simulation_quick_select_span(user)
    user ? nil : GUEST_SIMULATION_QUICK_SELECT_SPAN
  end

  def alert_quota_left?(user)
    able_to_go_off = [user.indicator_alerts, user.price_alerts].map { it.active.where(asset: Asset.still_quoted) }
    within_limit?(active_alert_limit(user), able_to_go_off.sum(&:count))
  end

  def saved_screener_quota_left?(user)
    within_limit?(saved_screener_limit(user), user.saved_screeners.count)
  end

  def notify_saved_screener?(user) = pro?(user)

  def arena_agent_limit(user)
    pro?(user) ? PRO_ARENA_AGENTS : FREE_ARENA_AGENTS
  end

  def arena_agent_quota_left?(user)
    within_limit?(arena_agent_limit(user), user.arena_agents.count)
  end

  def arena_follow_limit(user)
    pro?(user) ? nil : FREE_ARENA_FOLLOWS
  end

  def arena_follow_quota_left?(user)
    within_limit?(arena_follow_limit(user), user.arena_follows.current.size)
  end

  def daily_backtest_limit(user)
    pro?(user) ? PRO_DAILY_BACKTESTS : FREE_DAILY_BACKTESTS
  end

  def email_arena_trades?(user) = pro?(user)

  def publish_arena_agent?(user) = pro?(user)

  def check_arena_settings?(user) = pro?(user)

  def within_limit?(limit, used)
    limit.nil? || used < limit
  end

  def remaining(limit, used)
    limit && [limit - used, 0].max
  end

  def pro?(user)
    user&.pro? || false
  end
  private_class_method :pro?
end
