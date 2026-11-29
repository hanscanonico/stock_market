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
    return nil unless current_user && screener_scan_limit

    [screener_scan_limit - screener_scans_used, 0].max
  end

  def screener_scan_allowed?(fingerprint)
    return true unless screener_scan_limit

    ScreenerUsage.recorded?(current_user, fingerprint) || screener_scans_used < screener_scan_limit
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
