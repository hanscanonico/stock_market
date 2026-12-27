# frozen_string_literal: true

module Assistant
  class CreateIndicatorAlert < Tool
    include Condition

    tool_name "create_indicator_alert"
    title "Create an indicator alert"
    description "Emails the user when an indicator of one asset meets a condition at a daily close: RSI 14 below 30, " \
                "or SMA 50 crossing above SMA 200."
    takes({ symbol: SYMBOL, **CONDITION,
            once: { type: "boolean",
                    description: "To stop after the first email. Otherwise it emails at every close that meets the " \
                                 "condition: prefer a crossing, which says it once." } },
          required: ["symbol", *NEEDED])
    annotations(**WRITES, idempotent_hint: false)

    def answer(symbol:, once: false, **condition)
      attributes = { asset: asset_named(symbol), repeat: !once, **condition_of(**condition) }
      alert = IndicatorAlerts::CreateService.call(user: user, attributes: attributes)
      refuse(alert, because: :no_alert) unless alert.persisted?

      { alert: "created", **IndicatorAlertFacts.new([alert]).rows.sole }
    end
  end
end
