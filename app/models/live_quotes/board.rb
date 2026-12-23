# frozen_string_literal: true

module LiveQuotes
  # The last known quotes. Pages only read them here, and a job fetches the ones asked for (ADR 0026).
  class Board
    FEATURE = :live_quotes
    KEPT_FOR = 30.minutes
    ASKED_FOR = 10.seconds
    UNKNOWN_FOR = 1.hour
    REQUESTS_PER_MINUTE = 30
    # Lists cost the most requests, and must not use up those of the pages about one asset.
    LIST_REQUESTS_PER_MINUTE = 20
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
        newest = quotes.to_h do |quote|
          known = [quote, kept[quote.symbol]].compact
          [key(quote.symbol), known.max_by(&:at).with(fetched_at: quote.fetched_at, points: latest_points(known),
                                                      drawn_at: known.filter_map(&:drawn_at).max)]
        end
        Rails.cache.write_multi(newest, expires_in: KEPT_FOR)
        settle(quotes.map(&:symbol), asked)
      end

      # Each symbol is fetched once at a time, however many people look at it. A lock per symbol would cost the
      # cache four statements each, so two pages asking in the same instant can both be served.
      def ask_for(symbols, day: false)
        return if symbols.empty? || paused?

        asked = symbols - answers_to(symbols).keys
        return if asked.empty?

        mark(asked, "asked", ASKED_FOR)
        RefreshLiveQuotesJob.perform_later(asked, day: day)
      end

      # Whether the source can still give a quote for one of these symbols.
      def expected?(*symbols)
        symbols.any? && enabled? && !paused? && answers_to(symbols).values.count("unknown") < symbols.size
      end

      def pause(duration) = Rails.cache.write("live_quotes/paused", true, expires_in: duration)

      # The imports, and the Arena's trades after them, need the same source more than the pages do.
      def paused?
        Rails.cache.exist?("live_quotes/paused") ||
          AssetSyncRun.status_running.exists?(created_at: IMPORT_WINDOW.ago..)
      end

      def request_allowed?(list: false)
        (!list || within?(LIST_REQUESTS_PER_MINUTE, "list_requests")) && within?(REQUESTS_PER_MINUTE, "requests")
      end

      private

      def latest_points(quotes) = quotes.select(&:points).max_by(&:drawn_until)&.points

      # A symbol the source left out isn't asked for again at once.
      def settle(answered, asked)
        Rails.cache.delete_multi((asked & answered).map { |symbol| asked_key(symbol) })
        mark(asked - answered, "unknown", UNKNOWN_FOR)
      end

      def mark(symbols, answer, duration)
        Rails.cache.write_multi(symbols.to_h { |symbol| [asked_key(symbol), answer] }, expires_in: duration)
      end

      # { symbol => "asked" or "unknown" }
      def answers_to(symbols)
        keys = symbols.index_by { |symbol| asked_key(symbol) }
        Rails.cache.read_multi(*keys.keys).transform_keys(keys)
      end

      def within?(most, counter)
        minute = Time.current.to_i / 60
        Rails.cache.increment("live_quotes/#{counter}/#{minute}", 1, expires_in: 2.minutes).to_i.between?(1, most)
      end

      def key(symbol) = "live_quotes/v2/#{symbol}"
      def asked_key(symbol) = "live_quotes/asked/#{symbol}"
    end
  end
end
