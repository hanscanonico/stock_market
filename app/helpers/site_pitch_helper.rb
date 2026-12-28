# frozen_string_literal: true

module SitePitchHelper
  # The Arena ends its pages with an invitation of its own, and the others help, sell or sign in.
  AREAS_WITHOUT_PITCH = %w[arena errors oauth pages stock_alerts subscriptions users].freeze

  # The home page opens on it.
  def site_pitch?
    !user_signed_in? && AREAS_WITHOUT_PITCH.exclude?(controller_path.split("/").first) && !current_page?(root_path)
  end

  def site_free_plan
    limits = { tests: Entitlement::FREE_DAILY_BACKTESTS, alerts: Entitlement::FREE_ACTIVE_ALERTS,
               screens: Entitlement::FREE_SAVED_SCREENERS }
    parts = limits.to_h { |name, count| [name, t(name, scope: "site_pitch.free_parts", count: count)] }
    t("site_pitch.free", **parts)
  end

  def site_steps
    { test: new_arena_backtest_path, find: screeners_path, told: stock_alerts_path }
      .map { |step, path| [*t(%i[name text], scope: [:site_pitch, :steps, step]), path] }
  end
end
