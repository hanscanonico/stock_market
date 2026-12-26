# frozen_string_literal: true

# The strip of markets above the home page, and the index in the header of the other pages.
module MainMarketsHelper
  def market_name(asset) = t("live_quotes.markets.#{asset.symbol.gsub(/\W/, '').downcase}")

  # In the width of a third of a phone.
  def market_status(live)
    return moving_status(live) if live.moving?
    return "#{t('live_quotes.futures')} #{signed_change(live.extended_change)}" if live.extended_today&.futures?

    listed_close(live.date)
  end

  def shared_market_state(markets)
    LiveQuotes::PriceList.shared_by_most(markets.prices.map { |live| market_state(live) })
  end

  # The strip says once what most prices share: only a screen reader needs it beside each of them.
  def market_status_tag(live, shared: nil)
    hidden = "visually-hidden" if shared && market_state(live) == shared
    tag.span(market_status(live), class: ["live-quote-status is-#{shown_status(live.status)}", hidden])
  end

  # Kept from page to page, so not one for both languages: each has its own index.
  def header_index_id = "header_index_#{I18n.locale}"

  def header_index_shown?
    opened_on_it = [root_path, instruments_path, current_markets_path, instrument_path(LiveQuotes::HeaderIndex.symbol)]
    LiveQuotes::Board.enabled? && opened_on_it.exclude?(request.path)
  end

  # Shown beside the price during a session only, when it would pass for one of the day.
  def header_index_close(live)
    listed_close(live.date) unless live.moving? || live.extended_today&.futures?
  end

  private

  # The change of its futures takes the place of the day that an index closed on.
  def market_state(live) = (price_state(live) unless live.extended_today&.futures?)
end
