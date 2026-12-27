# frozen_string_literal: true

module Assistant
  # The active alerts of a user, on prices and indicators together.
  module AlertLimit
    private

    def active_alerts
      { used: Entitlement.active_alerts(user), limit: Entitlement.active_alert_limit(user),
        counts: "price and indicator alerts" }.compact
    end
  end
end
