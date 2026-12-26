# frozen_string_literal: true

module LiveQuotes
  # The last known quotes. Pages only read them here, and a job fetches the ones asked for (ADR 0026).
  class Board
    FEATURE = :live_quotes
    KEPT_FOR = 30.minutes
    # Until the morning's catch-up has stored it, and less than the 15.5 hours before Paris and London open again.
    CLOSING_PRICE_KEPT_FOR = 15.hours
    ASKED_FOR = 10.seconds
    UNKNOWN_FOR = 5.minutes
    REQUESTS_PER_MINUTE = 30
    # Lists cost the most requests, and must not use up those of the pages about one asset.
    LIST_REQUESTS_PER_MINUTE = 20
    # Not the cache's own expiry: Solid Cache deletes each expired entry it reads with a statement of its own.
    Kept = Data.define(:value, :until)
    # The nightly imports drain within 7 minutes; a run that never ends must not stop the quotes for good.
    IMPORT_WINDOW = 20.minutes

    class << self
      def enabled? = Flipper.enabled?(FEATURE)

      def read(symbols)
        return {} unless enabled?

        read_kept(symbols.map { |symbol| key(symbol) }).values.index_by(&:symbol)
      end

      def write(quotes, asked:)
        kept = read(quotes.map(&:symbol))
        newest = quotes.map { |quote| quote.after(kept[quote.symbol]) }
        now = Time.current
        Rails.cache.write_multi(newest.to_h { |quote| [key(quote.symbol), Kept.new(quote, kept_until(quote, now))] })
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

      # Whether a job is still to bring one of these quotes.
      def on_its_way?(symbols) = symbols.any? && answers_to(symbols).value?("asked")

      # Nobody waits for these any more. They aren't asked for again at once either.
      def put_off(symbols)
        mark(answers_to(symbols).select { |_, answer| answer == "asked" }.keys, "put off", ASKED_FOR)
      end

      def pause(duration) = Rails.cache.write("live_quotes/paused", true, expires_in: duration)

      # The imports, and the Arena's trades after them, need the same source more than the pages do.
      def paused? = Rails.cache.exist?("live_quotes/paused") || importing?

      def importing? = AssetSyncRun.status_running.exists?(created_at: IMPORT_WINDOW.ago..)

      def request_allowed?(list: false)
        (!list || within?(LIST_REQUESTS_PER_MINUTE, "list_requests")) && within?(REQUESTS_PER_MINUTE, "requests")
      end

      # Room for +requests+ more this minute, without taking it.
      def full?(requests: 2) = Rails.cache.read(counter_key("requests")).to_i + requests > REQUESTS_PER_MINUTE

      private

      def kept_until(quote, now)
        [now + KEPT_FOR, quote.closed_at&.+(CLOSING_PRICE_KEPT_FOR)].compact.max
      end

      # A symbol the source left out isn't asked for again at once.
      def settle(answered, asked)
        Rails.cache.delete_multi((asked & answered).map { |symbol| asked_key(symbol) })
        mark(asked - answered, "unknown", UNKNOWN_FOR)
      end

      def mark(symbols, answer, duration)
        kept = Kept.new(answer, duration.from_now)
        Rails.cache.write_multi(symbols.to_h { |symbol| [asked_key(symbol), kept] })
      end

      # { symbol => "asked", "put off" or "unknown" }
      def answers_to(symbols)
        keys = symbols.index_by { |symbol| asked_key(symbol) }
        read_kept(keys.keys).transform_keys(keys)
      end

      def read_kept(keys)
        Rails.cache.read_multi(*keys).select { |_, kept| kept.until.future? }.transform_values(&:value)
      end

      def within?(most, counter)
        Rails.cache.increment(counter_key(counter), 1, expires_in: 2.minutes).to_i.between?(1, most)
      end

      def counter_key(counter) = "live_quotes/#{counter}/#{Time.current.to_i / 60}"

      def key(symbol) = "live_quotes/v6/#{symbol}"
      def asked_key(symbol) = "live_quotes/asked/v2/#{symbol}"
    end
  end
end
