# frozen_string_literal: true

module LiveQuotes
  # The last known quotes. Pages only read them here, and a job fetches the ones asked for (ADR 0026).
  class Board
    FEATURE = :live_quotes
    KEPT_FOR = 30.minutes
    ASKED_FOR = 10.seconds
    UNKNOWN_FOR = 1.hour
    REQUESTS_PER_MINUTE = 30
    # The nightly imports drain within 7 minutes; a run that never ends must not stop the quotes for good.
    IMPORT_WINDOW = 20.minutes

    class << self
      def enabled? = Flipper.enabled?(FEATURE)

      def read(symbols)
        return {} unless enabled?

        Rails.cache.read_multi(*symbols.map { |symbol| key(symbol) }).values.index_by(&:symbol)
      end

      # The source answers from several caches, so a later answer can hold an older price.
      def write(quotes, asked:)
        kept = read(quotes.map(&:symbol))
        quotes.each do |quote|
          newest = [quote, kept[quote.symbol]].compact.max_by(&:at)
          Rails.cache.write(key(quote.symbol), newest.with(fetched_at: quote.fetched_at), expires_in: KEPT_FOR)
        end
        settle(quotes.map(&:symbol), asked)
      end

      # Each symbol is fetched once at a time, however many people look at it.
      def ask_for(symbols)
        return if paused?

        asked = symbols.select do |symbol|
          Rails.cache.write(asked_key(symbol), "asked", unless_exist: true, expires_in: ASKED_FOR)
        end
        RefreshLiveQuotesJob.perform_later(asked) if asked.any?
      end

      def awaited?(symbol) = Rails.cache.read(asked_key(symbol)) == "asked"

      def pause(duration) = Rails.cache.write("live_quotes/paused", true, expires_in: duration)

      # The imports, and the Arena's trades after them, need the same source more than the pages do.
      def paused?
        Rails.cache.exist?("live_quotes/paused") ||
          AssetSyncRun.status_running.exists?(created_at: IMPORT_WINDOW.ago..)
      end

      def request_allowed?
        minute = Time.current.to_i / 60
        Rails.cache.increment("live_quotes/requests/#{minute}", 1, expires_in: 2.minutes).to_i
             .between?(1, REQUESTS_PER_MINUTE)
      end

      private

      # A symbol the source left out isn't asked for again at once.
      def settle(answered, asked)
        (asked & answered).each { |symbol| Rails.cache.delete(asked_key(symbol)) }
        (asked - answered).each { |symbol| Rails.cache.write(asked_key(symbol), "unknown", expires_in: UNKNOWN_FOR) }
      end

      def key(symbol) = "live_quotes/v1/#{symbol}"
      def asked_key(symbol) = "live_quotes/asked/#{symbol}"
    end
  end
end
