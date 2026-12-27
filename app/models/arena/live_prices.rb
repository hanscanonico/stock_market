# frozen_string_literal: true

module Arena
  # The newest prices of some assets and of the S&P 500, all of them or none. See docs/adr/0029-arena-current-values.md.
  class LivePrices
    # Seconds.
    WHILE_TRADING = 60
    # Under WHILE_TRADING, so that a page's next question renews its prices and another reader's doesn't.
    FRESH_FOR = 45.seconds
    # Five requests to the source, out of the 20 a minute that all lists share.
    MOST = 100
    ZONE = "America/New_York"

    # The block gives the assets, and is only called once the S&P 500 has a price or a page asks for them.
    def initialize(&assets)
      @held = assets
    end

    # Compared at one moment, so nothing is shown until all the prices are there.
    def known?
      return @known if defined?(@known)

      @known = benchmark_quoted? && !crowded? && (missing.empty? || !(awaited? || LiveQuotes::Board.paused?))
    end

    # The page keeps what it shows until these prices come, or if they came while it was being drawn.
    def awaited?
      return false if benchmark.nil? || crowded?

      missing.empty? ? !known? : LiveQuotes::Board.expected?(*missing)
    end

    def benchmark
      return @benchmark if defined?(@benchmark)

      @benchmark = Asset.find_by(symbol: Benchmark::SYMBOL)
    end

    # Our closes only learn of a split at night: on that day the last one stands.
    def newest(asset_id)
      live = prices.fetch(asset_id)
      live.ahead_of_closes? ? live.price : live.asset.current_price
    end

    def fetched_at(asset_id) = prices.fetch(asset_id).price_fetched_at

    # Nil for a last close.
    def quoted_at(asset_id) = prices.fetch(asset_id).then { |live| live.local_time if live.quoted? }

    # A share can also close, in our data, before the S&P 500 does.
    def moved?(asset_id)
      live = prices.fetch(asset_id)
      live.ahead_of_closes? || live.asset.current_price_date.to_date > benchmark.current_price_date
    end

    def newest_at = prices.each_value.reject(&:without_quote?).map(&:local_time).max.in_time_zone(ZONE)

    def stale_symbols
      return [] if crowded?

      prices.each_value.select(&:stale?).map { |live| live.asset.symbol }.reject { |symbol| fetched_lately?(symbol) }
    end

    def next_update
      return LiveQuotes::InstrumentPrice::WHEN_CLOSED if benchmark.nil? || crowded?
      return LiveQuotes::InstrumentPrice::WHEN_AWAITED if awaited? || LiveQuotes::Board.expected?(*stale_symbols)

      prices.each_value.map(&:pace).min.clamp(WHILE_TRADING..)
    end

    private

    # Most pages are opened with no price at hand, by a robot more often than not: one read settles those.
    def benchmark_quoted? = LiveQuotes::Board.read([Benchmark::SYMBOL]).any? && benchmark.present?

    def crowded? = prices.size > MOST

    def fetched_lately?(symbol) = quotes[symbol]&.fetched_at&.after?(FRESH_FOR.ago)

    def missing = prices.each_value.select(&:quote_awaited?).map { |live| live.asset.symbol }

    # { asset id => its newest price }
    def prices
      @prices ||= assets.to_h do |asset|
        [asset.id, LiveQuotes::InstrumentPrice.new(asset: asset, quote: quotes[asset.symbol])]
      end
    end

    def quotes = @quotes ||= LiveQuotes::Board.read(assets.map(&:symbol))

    def assets = @assets ||= [*@held.call, benchmark].compact.uniq(&:id)
  end
end
