# frozen_string_literal: true

module LiveQuotes
  # Futures trade almost around the clock, and say where an index stands while New York is closed (ADR 0026).
  class IndexFutures
    KEY = "live_quotes/futures/v1"
    INDEXES = PriceSources::YahooIndexFuturesService::FUTURES.keys.freeze
    # The source moves on to the next contract between these days before the third Friday, a jump that isn't a move.
    CHANGE_OF_CONTRACT = (4..8)

    class << self
      # The same quotes. Those of an index whose session is over have its futures, if they are known.
      def beside(quotes)
        return quotes if quotes.none? { |quote| closed_index?(quote) } || contract_changes? || week_over?

        futures = newest
        quotes.map { |quote| closed_index?(quote) ? quote.with(extended: futures[quote.symbol]) : quote }
      end

      private

      def closed_index?(quote)
        INDEXES.include?(quote.symbol) && !Time.current.between?(quote.opens_at, quote.closes_at)
      end

      def newest
        known = Rails.cache.read(KEY)
        return known if known
        return {} unless Board.request_allowed?(list: true)

        PriceSources::YahooIndexFuturesService.call.tap { Rails.cache.write(KEY, it, expires_in: Quote::EXTENDED_FRESH_FOR) }
      rescue PriceSources::FetchError => e
        Rails.logger.warn("#{name}: #{e.message}")
        {}
      end

      # Futures stop at 5 p.m. on Fridays and start again at 6 p.m. on Sundays.
      def week_over?
        now = new_york
        now.saturday? || (now.friday? && now.hour >= 17) || (now.sunday? && now.hour < 18)
      end

      def new_york = Time.current.in_time_zone("America/New_York")

      def contract_changes?
        today = new_york.to_date
        QuarterlyExpiries::MONTHS.include?(today.month) &&
          CHANGE_OF_CONTRACT.cover?((QuarterlyExpiries.third_friday(today.year, today.month) - today).to_i)
      end
    end
  end
end
