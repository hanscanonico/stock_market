# frozen_string_literal: true

# What a device shows of the alerts that just went off. Its title is the subject of their email.
class AlertNotification
  # Phones cut what comes after.
  LINES = 3

  class << self
    # Nil once they are all deleted. +prices+ are those of IndicatorAlertMailer.triggered.
    def of_prices(alerts)
      return if alerts.empty?

      build(alerts, title: helpers.price_alerts_subject(alerts), detail: helpers.price_alert_moment(alerts.first),
                    outcomes: alerts.map { |alert| helpers.price_alert_outcome(alert) })
    end

    def of_indicators(alerts, prices: [])
      return if alerts.empty?

      email = IndicatorAlerts::FiredEmail.build(alerts: alerts, prices: prices)
      build(alerts, title: helpers.alert_email_subject(email), detail: helpers.fired_alert_values(email.items.first),
                    outcomes: alerts.map { |alert| helpers.alert_condition_summary(alert) })
    end

    private

    def build(alerts, title:, detail:, outcomes:)
      symbols = alerts.map { |alert| alert.asset.symbol }
      { title: title, body: alerts.one? ? detail.upcase_first : listed(symbols, outcomes), path: path_to(symbols.uniq) }
    end

    def listed(symbols, outcomes)
      symbols.zip(outcomes).first(LINES).map { |line| line.join(I18n.t("arena.colon")) }.join("\n")
    end

    def path_to(symbols)
      return routes.indicator_alerts_path if symbols.many?

      routes.instrument_path(symbol: symbols.first, **LocalizedPath.url_options)
    end

    def routes = Rails.application.routes.url_helpers
    def helpers = ApplicationController.helpers
  end
end
