# frozen_string_literal: true

module LiveQuotesHelper
  # A stream replaces what is in this element and never the element, so its controller goes on.
  def live_quotes_attributes(id, url)
    return {} unless LiveQuotes::Board.enabled?

    { id: id, data: { controller: "live-quotes", live_quotes_url_value: url,
                      action: "visibilitychange@document->live-quotes#resume" } }
  end

  def live_list_attributes(list)
    return {} if list.symbols.empty?

    live_quotes_attributes("live_list", live_prices_path(symbols: list.symbols.join(",")))
  end

  def list_price_note(list)
    followed = LiveQuotes::Board.enabled? && list.symbols.any?
    followed ? t("live_quotes.list_note") : t("assets.index.price_note")
  end

  # In the width of a third of a phone.
  def market_status(live)
    return t("live_quotes.status.#{live.status}") if live.moving?

    t("live_quotes.status.daily", date: l(live.date, format: t("live_quotes.short_date")))
  end

  def market_name(asset) = t("live_quotes.markets.#{asset.symbol.gsub(/\W/, '').downcase}")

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
