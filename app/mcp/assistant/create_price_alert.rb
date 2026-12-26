# frozen_string_literal: true

module Assistant
  class CreatePriceAlert < Tool
    tool_name "create_price_alert"
    title "Create a price alert"
    description "Sets an alert that emails the user once, as soon as an asset reaches a price: a rise if it is above " \
                "the newest price, a fall if it is below. For a move in percent, work the price out from get_asset."
    input_schema(
      properties: { symbol: SYMBOL, price: { type: "number", exclusiveMinimum: 0,
                                             description: "In the currency or unit that get_asset gives" } },
      required: %w[symbol price]
    )
    annotations(**WRITES, idempotent_hint: false)

    def answer(symbol:, price:)
      live = NewestPrices.of([asset_named(symbol)]).sole
      alert = PriceAlerts::CreateService.call(user: user, attributes: { asset: live.asset, price: price }, live: live)
      refuse(alert) unless alert.persisted?

      now = AssetFacts.new(live, page: nil).brief
      { alert: "created", **AlertFacts.of(alert), price_now: now[:price], as_of: now[:as_of] }
    end

    private

    def refuse(alert)
      raise Refusal, over_the_limit if alert.errors.of_kind?(:base, :alert_quota_exceeded)

      raise Refusal, I18n.t("assistant.no_alert", reason: alert.errors.full_messages.to_sentence)
    end

    def over_the_limit
      I18n.t("assistant.limits.alerts", count: Entitlement.active_alert_limit(user), url: pricing_url,
                                        alerts: "#{@site}#{routes.indicator_alerts_path}")
    end
  end
end
