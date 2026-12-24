# frozen_string_literal: true

# Warns if the source stops giving current prices: pages go back to the closes and alerts wait, without an error.
class LiveQuotesCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :quotes

  # Bitcoin trades around the clock, and this fund stands for the shares.
  SYMBOLS = %w[BTC-USD SPY].freeze
  # Longer than the delay of any exchange.
  OLD_AFTER = 45.minutes

  # A quote is kept for 30 minutes and this runs every 15, so a short refusal or an import leaves the last one.
  def perform
    return unless LiveQuotes::Board.enabled?

    LiveQuotes::NewestPricesService.call(Asset.where(symbol: SYMBOLS).to_a)
    quotes = LiveQuotes::Board.read(SYMBOLS)
    missing = SYMBOLS.reject { |symbol| quotes[symbol] && !stopped?(quotes[symbol]) }
    return if missing.empty?

    last = quotes.transform_values { |quote| quote.at.iso8601 }
    alert("no current price for #{missing.join(', ')}", extra: { last: last })
  end

  private

  # Prices all from before the opening: a holiday, for which the source may still give hours.
  def stopped?(quote)
    now = Time.current
    quote.trading?(now) && quote.at >= quote.opens_at && quote.at < now - OLD_AFTER
  end
end
