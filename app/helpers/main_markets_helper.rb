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

  # With +told+, the strip gives it once for most prices: only a screen reader needs it beside this one.
  def market_status_tag(live, told: false)
    tag.span(market_status(live), class: [market_status_class(live), ("visually-hidden" if told)])
  end

  # For several markets, whose times differ.
  def shared_status_tag(live)
    text = live.moving? ? t("live_quotes.status.#{shown_status(live.status)}") : listed_close(live.date)
    tag.span(text, class: market_status_class(live), aria: { hidden: true })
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

  def market_status_class(live) = "live-quote-status is-#{shown_status(live.status)}"
end
