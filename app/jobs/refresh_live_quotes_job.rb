# frozen_string_literal: true

# Runs in a worker because the native HTTP library must not be able to crash the web process (ADR 0010).
class RefreshLiveQuotesJob < ApplicationJob
  # Whoever asked has gone, or their page has asked again.
  EXPIRES_AFTER = 30.seconds
  PAUSE = 1.minute
  PAUSE_ONCE_REFUSED = 15.minutes

  queue_as :quotes

  def perform(symbols, day: false)
    return if enqueued_at && enqueued_at < EXPIRES_AFTER.ago

    symbols.each_slice(PriceSources::YahooQuotesService::MAX_SYMBOLS) do |slice|
      break if LiveQuotes::Board.paused? || !LiveQuotes::Board.request_allowed?(list: symbols.many?)

      LiveQuotes::Board.write(PriceSources::YahooQuotesService.call(symbols: slice, day: day), asked: slice)
    end
  rescue PriceSources::FetchError => e
    refused = e.is_a?(PriceSources::YahooQuotesService::RateLimitedError)
    LiveQuotes::Board.pause(refused ? PAUSE_ONCE_REFUSED : PAUSE)
    logger.warn("RefreshLiveQuotesJob: #{e.message}")
  end
end
