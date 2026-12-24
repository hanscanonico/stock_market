# frozen_string_literal: true

# Pages ask for current prices once their scripts run. Asking as a browser opens the page has them ready by then.
module QuoteRequests
  include CrawlerDetection

  private

  # The page does without if the queue is down.
  def ask_as_the_page_opens
    yield if LiveQuotes::Board.enabled? && opened_by_a_browser?
  rescue StandardError => e
    Sentry.capture_exception(e)
  end

  # Crawlers would use up the requests (ADR 0026). The second header marks a page loaded in case somebody opens it.
  def opened_by_a_browser?
    request.headers["Sec-Fetch-Dest"] == "document" && request.headers["Sec-Purpose"].blank? && !crawler?
  end

  # The day's prices come in the same request, and only make its answer heavier.
  def ask_for_list(*lists)
    LiveQuotes::Board.ask_for(lists.flat_map(&:stale_symbols).uniq, day: lists.any? { it.try(:undrawn?) })
  end

  def ask_for_instrument(live)
    LiveQuotes::Board.ask_for([live.asset.symbol], day: true) if live.stale? || live.undrawn?
    LiveQuotes::Board.ask_for([LiveQuotes::EuroPrice::PAIR]) if helpers.euros_shown? && live.in_euros&.stale?
  end

  def ask_for_movers(today)
    LiveQuotes::MoversBoard.ask if today.stale?
  end

  # A page asks no more once paused with its prices, or without any price to follow.
  def answer_until(seconds)
    seconds = 0 if seconds.nil? || (helpers.prices_paused? && seconds > LiveQuotes::InstrumentPrice::WHEN_AWAITED)
    response.headers["X-Next-Update"] = seconds.to_s
    response.headers["X-Robots-Tag"] = "noindex"
  end
end
