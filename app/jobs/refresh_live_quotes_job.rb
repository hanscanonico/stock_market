# frozen_string_literal: true

# Runs in a worker because the native HTTP library must not be able to crash the web process (ADR 0010).
class RefreshLiveQuotesJob < ApplicationJob
  # Whoever asked has gone, or their page has asked again.
  EXPIRES_AFTER = 30.seconds
  PAUSE = 1.minute
  PAUSE_ONCE_REFUSED = 15.minutes

  queue_as :quotes

  before_perform { throw :abort if enqueued_at && enqueued_at < EXPIRES_AFTER.ago }

  rescue_from PriceSources::FetchError do |error|
    refused = error.is_a?(PriceSources::LiveRequest::RateLimitedError)
    LiveQuotes::Board.pause(refused ? PAUSE_ONCE_REFUSED : PAUSE)
    LiveQuotes::Board.give_up(arguments.first.to_a)
    logger.warn("#{self.class.name}: #{error.message}")
  end

  def perform(symbols, day: false)
    symbols.each_slice(PriceSources::YahooQuotesService::MAX_SYMBOLS) do |slice|
      if LiveQuotes::Board.paused? || !LiveQuotes::Board.request_allowed?(list: symbols.many?)
        break LiveQuotes::Board.give_up(symbols)
      end

      quotes = PriceSources::YahooQuotesService.call(symbols: slice, day: day)
      LiveQuotes::Board.write(LiveQuotes::IndexFutures.beside(quotes), asked: slice)
    end
  end
end
