# frozen_string_literal: true

module Assistant
  module AlertLimit
    private

    def active_alerts
      { used: Entitlement.active_alerts(user), limit: Entitlement.active_alert_limit(user),
        counts: "price and indicator alerts" }.compact
    end
  end
end
