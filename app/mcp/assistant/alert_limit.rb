# frozen_string_literal: true

module Assistant
  # The active alerts of a user, on prices and indicators together.
  module AlertLimit
    private

    def active_alerts
      { used: Entitlement.active_alerts(user), limit: Entitlement.active_alert_limit(user),
        counts: "price and indicator alerts" }.compact
    end

    def refuse(alert)
      raise Refusal, over_the_limit if alert.errors.of_kind?(:base, :alert_quota_exceeded)

      raise Refusal, I18n.t("assistant.no_alert", reason: alert.errors.full_messages.to_sentence)
    end

    def over_the_limit
      I18n.t("assistant.limits.alerts", count: Entitlement.active_alert_limit(user), url: pricing_url,
                                        alerts: address_of(:indicator_alerts_path))
    end
  end
end
