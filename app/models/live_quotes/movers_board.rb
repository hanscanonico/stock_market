# frozen_string_literal: true

module LiveQuotes
  # Keeps the market's movers as Board keeps the quotes, and shares its pauses and its limit (ADR 0026).
  class MoversBoard
    KEY = "live_quotes/movers/v1"
    ASKED_KEY = "live_quotes/movers/asked"

    class << self
      def read = (Rails.cache.read(KEY) if Board.enabled?)

      # An empty answer is kept too, so that nobody asks again at once.
      def write(movers)
        newest = [movers, read].compact.max_by { |known| known.at.to_i }
        Rails.cache.write(KEY, newest.with(fetched_at: movers.fetched_at), expires_in: Board::KEPT_FOR)
        Rails.cache.delete(ASKED_KEY)
      end

      def ask
        return if awaited? || Board.paused?

        Rails.cache.write(ASKED_KEY, true, expires_in: Board::ASKED_FOR)
        RefreshMarketMoversJob.perform_later
      end

      def awaited? = Rails.cache.exist?(ASKED_KEY)
    end
  end
end
