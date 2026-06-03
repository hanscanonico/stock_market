# frozen_string_literal: true

module ScreenerTracking
  extend ActiveSupport::Concern

  included do
    helper_method :screener_scans_remaining
  end

  def screener_scans_used
    @screener_scans_used ||= current_user ? ScreenerUsage.used_today(current_user) : 0
  end

  def screener_scans_remaining
    return nil unless current_user&.free?

    [Ability::FREE_SCREENER_DAILY_LIMIT - screener_scans_used, 0].max
  end

  def screener_scan_allowed?(fingerprint)
    return true if current_user&.pro?

    ScreenerUsage.recorded?(current_user, fingerprint) ||
      screener_scans_used < Ability::FREE_SCREENER_DAILY_LIMIT
  end

  def record_screener_scan(fingerprint)
    return unless current_user&.free?

    ScreenerUsage.record!(current_user, fingerprint)
    @screener_scans_used = nil
  end
end
