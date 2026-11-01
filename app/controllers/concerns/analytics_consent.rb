# frozen_string_literal: true

# Copies the browser's consent onto the user, for events raised with no browser to ask (docs/adr/0008-funnel-events.md).
module AnalyticsConsent
  extend ActiveSupport::Concern

  # Keep in sync with cookie_consent_controller.js, which sets this cookie.
  COOKIE = :cookie_consent
  ACCEPTED = "accepted"

  included do
    before_action :record_signed_in_user_analytics_consent
  end

  private

  def record_signed_in_user_analytics_consent
    record_analytics_consent(current_user) if analytics_accepted? && user_signed_in?
  end

  def record_analytics_consent(user)
    return if !analytics_accepted? || user.analytics_consented_at?

    user.update_column(:analytics_consented_at, Time.current)
  end

  def analytics_accepted?
    cookies[COOKIE] == ACCEPTED
  end
end
