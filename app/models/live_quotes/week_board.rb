# frozen_string_literal: true

module LiveQuotes
  # Keeps the weeks somebody asked to see as Board keeps the quotes, and shares its pauses and its limit (ADR 0026).
  class WeekBoard
    KEPT_FOR = 1.hour

    class << self
      def read(symbol) = (Rails.cache.read(key(symbol)) if Board.enabled?)

      # An empty answer is kept too, so that nobody asks again at once.
      def write(week)
        Rails.cache.write(key(week.symbol), week, expires_in: KEPT_FOR)
        Rails.cache.delete(asked_key(week.symbol))
      end

      def ask(symbol)
        return if awaited?(symbol) || Board.paused? || read(symbol)&.fresh?(Time.current)

        Rails.cache.write(asked_key(symbol), true, expires_in: Board::ASKED_FOR)
        RefreshWeekPricesJob.perform_later(symbol)
      end

      def awaited?(symbol) = Rails.cache.exist?(asked_key(symbol))

      private

      def key(symbol) = "live_quotes/weeks/v1/#{symbol}"
      def asked_key(symbol) = "live_quotes/weeks/asked/#{symbol}"
    end
  end
end
