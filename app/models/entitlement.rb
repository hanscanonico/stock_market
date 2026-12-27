# frozen_string_literal: true

# Every plan rule, stated once (docs/adr/0014-entitlement.md). A nil limit means unlimited.
module Entitlement
  FREE_ACTIVE_ALERTS = 1
  FREE_SAVED_SCREENERS = 1
  FREE_DAILY_SCREENER_SCANS = 5
  FREE_ARENA_AGENTS = 1
  FREE_ARENA_FOLLOWS = 1
  FREE_DAILY_BACKTESTS = 10
  FREE_DAILY_ASSISTANT_CALLS = 50
  GUEST_DAILY_SIMULATIONS = 5

  # Fair use, on both plans: a pace, and what adds work every day.
  ASSISTANT_CALLS_PER_MINUTE = 30
  MOST_SAVED_SCREENERS = 100
  MOST_ARENA_AGENTS = 100

  module_function

  def active_alert_limit(user)
    pro?(user) ? nil : FREE_ACTIVE_ALERTS
  end

  def saved_screener_limit(user)
    pro?(user) ? nil : FREE_SAVED_SCREENERS
  end

  def daily_screener_scan_limit(user)
    pro?(user) ? nil : FREE_DAILY_SCREENER_SCANS
  end

  def daily_simulation_limit(user)
    user ? nil : GUEST_DAILY_SIMULATIONS
  end

  def alert_quota_left?(user)
    within_limit?(active_alert_limit(user), active_alerts(user))
  end

  # Those able to go off.
  def active_alerts(user)
    [user.indicator_alerts, user.price_alerts].sum { it.active.where(asset: Asset.still_quoted).count }
  end

  def saved_screener_cap(user) = saved_screener_limit(user) || MOST_SAVED_SCREENERS

  def saved_screener_quota_left?(user)
    user.saved_screeners.count < saved_screener_cap(user)
  end

  def notify_saved_screener?(user) = pro?(user)

  def arena_agent_limit(user)
    pro?(user) ? nil : FREE_ARENA_AGENTS
  end

  def arena_agent_cap(user) = arena_agent_limit(user) || MOST_ARENA_AGENTS

  def arena_agent_quota_left?(user)
    user.arena_agents.count < arena_agent_cap(user)
  end

  def arena_follow_limit(user)
    pro?(user) ? nil : FREE_ARENA_FOLLOWS
  end

  def arena_follow_quota_left?(user)
    within_limit?(arena_follow_limit(user), user.arena_follows.current.size)
  end

  def daily_backtest_limit(user)
    pro?(user) ? nil : FREE_DAILY_BACKTESTS
  end

  def daily_backtest_quota_left?(user)
    within_limit?(daily_backtest_limit(user), user.arena_backtests.created_since(24.hours.ago).count)
  end

  def daily_assistant_call_limit(user)
    pro?(user) ? nil : FREE_DAILY_ASSISTANT_CALLS
  end

  def email_arena_trades?(user) = pro?(user)

  def publish_arena_agent?(user) = pro?(user)

  def check_arena_settings?(user) = pro?(user)

  def free_limits?(user) = !pro?(user)

  def within_limit?(limit, used)
    limit.nil? || used < limit
  end

  def remaining(limit, used)
    limit && [limit - used, 0].max
  end

  # A running trial gives Pro's rights while users.plan stays free.
  def pro?(user)
    user.present? && (user.pro? || user.pro_trial_running?)
  end
  private_class_method :pro?
end
