# frozen_string_literal: true

# Copies the browser's consent onto the user, for events raised with no browser to ask (docs/adr/0008-funnel-events.md).
module AnalyticsConsent
  extend ActiveSupport::Concern

  # Keep in sync with cookie_consent_controller.js, which sets this cookie.
  COOKIE = :cookie_consent
  ACCEPTED = "accepted"
  REFUSED = "refused"

  included do
    before_action :mirror_signed_in_user_analytics_consent
  end

  private

  # For an event raised by a visitor without an account.
  def analytics_accepted? = cookies[COOKIE] == ACCEPTED

  # For an event counted as nobody's, whoever raised it.
  def analytics_consented? = current_user ? current_user.analytics_consented_at? : analytics_accepted?

  def mirror_signed_in_user_analytics_consent
    return unless user_signed_in?

    record_analytics_consent(current_user)
    withdraw_analytics_consent(current_user)
  end

  def record_analytics_consent(user)
    return if cookies[COOKIE] != ACCEPTED || user.analytics_consented_at?

    # update_column: recording consent must not depend on the rest of the record being valid.
    user.update_column(:analytics_consented_at, Time.current)
  end

  def withdraw_analytics_consent(user)
    return if cookies[COOKIE] != REFUSED || !user.analytics_consented_at?

    user.update_column(:analytics_consented_at, nil)
  end
end
