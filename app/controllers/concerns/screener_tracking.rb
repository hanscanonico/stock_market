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
    return nil unless current_user

    Entitlement.remaining(screener_scan_limit, screener_scans_used)
  end

  def screener_scan_allowed?(fingerprint)
    Entitlement.within_limit?(screener_scan_limit, screener_scans_used) ||
      ScreenerUsage.recorded?(current_user, fingerprint)
  end

  # A scan of today that already counts, or of a member who has no limit.
  def screener_scan_counted?(fingerprint)
    screener_scan_limit.nil? || ScreenerUsage.recorded?(current_user, fingerprint)
  end

  def record_screener_scan(fingerprint)
    return unless current_user && screener_scan_limit

    ScreenerUsage.record!(current_user, fingerprint)
    @screener_scans_used = nil
  end

  private

  def screener_scan_limit
    Entitlement.daily_screener_scan_limit(current_user)
  end
end
