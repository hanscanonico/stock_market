# frozen_string_literal: true

module LiveQuotesHelper
  # A stream replaces what is in this element and never the element, so its controller goes on.
  def live_quote_attributes(asset)
    return {} unless LiveQuotes::Board.enabled?

    { id: "live_quote", data: { controller: "live-quotes", action: "visibilitychange@document->live-quotes#resume",
                                live_quotes_url_value: live_quote_instrument_path(asset.symbol) } }
  end

  def live_quote_time(live)
    t("live_quotes.time", date: l(live.local_time.to_date, format: :session), place: live_quote_place(live.zone),
                          time: l(live.local_time, format: t("live_quotes.clock")))
  end

  def daily_change_date(asset)
    t("assets.show.delta_meta_session", date: l(asset.current_price_date, format: :session)) if asset.current_price_date
  end

  private

  def live_quote_place(zone)
    city = zone.split("/").last
    return city if city == "UTC"

    t("live_quotes.place", city: t("live_quotes.cities.#{city.downcase}", default: city.tr("_", " ")))
  end
end
