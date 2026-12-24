# frozen_string_literal: true

# Warns if the source stops giving current prices: pages go back to the closes and alerts wait, without an error.
class LiveQuotesCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :quotes

  # Bitcoin trades around the clock, and this fund stands for the shares.
  SYMBOLS = %w[BTC-USD SPY].freeze
  # Three silent runs in a row: a refusal pauses all requests for 15 minutes, and often ends there.
  TOLERATED = 25.minutes
  NEXT_RUN_WITHIN = 20.minutes
  # Longer than the delay of any exchange.
  OLD_AFTER = 45.minutes
  SILENT_SINCE = "live_quotes/silent_since"

  # Nothing is asked during an import or past the limit of requests, so there is nothing to learn then.
  def perform
    return if !LiveQuotes::Board.enabled? || LiveQuotes::Board.importing? || LiveQuotes::Board.full?

    silent = SYMBOLS.reject { |symbol| answers?(symbol) }
    return Rails.cache.delete(SILENT_SINCE) if silent.empty?

    since = silent_since
    return if since > TOLERATED.ago

    alert("the source gives no current prices", extra: { symbols: silent.join(", "), since: since.iso8601 })
  end

  private

  # Forgotten unless the next run is silent too, so that failures far apart don't add up.
  def silent_since
    since = Rails.cache.read(SILENT_SINCE) || Time.current
    Rails.cache.write(SILENT_SINCE, since, expires_in: NEXT_RUN_WITHIN)
    since
  end

  # Asked one by one, as the lists of prices can use up the requests that lists share.
  def answers?(symbol)
    asked_at = Time.current
    RefreshLiveQuotesJob.perform_now([symbol])
    quote = LiveQuotes::Board.read([symbol])[symbol]
    quote.present? && quote.fetched_at >= asked_at && !stopped?(quote)
  end

  # A share's prices all from before the opening are no failure: the source may give hours for a holiday.
  def stopped?(quote)
    now = Time.current
    quote.trading?(now) && quote.at < now - OLD_AFTER && (quote.at >= quote.opens_at || quote.zone == "UTC")
  end
end
