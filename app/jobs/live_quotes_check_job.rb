# frozen_string_literal: true

# Warns if the source stops giving current prices: pages go back to the closes and alerts wait, without an error.
class LiveQuotesCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :quotes

  # Bitcoin trades around the clock, and this fund stands for the shares.
  SYMBOLS = %w[BTC-USD SPY].freeze
  # A refusal pauses all requests for 15 minutes, and often ends there.
  TOLERATED = 30.minutes
  # Longer than the delay of any exchange.
  OLD_AFTER = 45.minutes
  SILENT_SINCE = "live_quotes/silent_since"

  # Requests stop during an import, so there is nothing to learn then.
  def perform
    return if !LiveQuotes::Board.enabled? || LiveQuotes::Board.importing?

    silent = SYMBOLS.reject { |symbol| answers?(symbol) }
    return Rails.cache.delete(SILENT_SINCE) if silent.empty?

    since = Rails.cache.fetch(SILENT_SINCE, expires_in: 1.day) { Time.current }
    return if since > TOLERATED.ago

    alert("the source gives no current prices", extra: { symbols: silent.join(", "), since: since.iso8601 })
  end

  private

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
