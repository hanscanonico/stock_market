# frozen_string_literal: true

module IndicatorAlerts
  # The alerts that go off at a price of a session still open, as [alert, InstrumentPrice] (ADR 0032).
  class SessionCheckService
    include Callable

    def call
      alerts = IndicatorAlert.active.where(during_session: true, asset: Asset.recently_priced)
                             .includes(:user, :asset).reject(&:in_cooldown?)
      prices = LiveQuotes::NewestPricesService.call(alerts.map(&:asset).uniq).select { |_, live| live.moving? }
      days = prices.transform_values(&:day_in_progress).compact
      readable = alerts.select { |alert| days[alert.asset_id]&.then { alert.readable_from?(it) } }
      fired = FireService.call(readable, newest: days)
      fired.map { |alert| [alert, prices.fetch(alert.asset_id)] }
    end
  end
end
