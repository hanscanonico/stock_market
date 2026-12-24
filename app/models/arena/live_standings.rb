# frozen_string_literal: true

module Arena
  # Open rounds and the S&P 500 at their newest prices, for display only. See docs/adr/0029-arena-current-values.md.
  class LiveStandings
    # Seconds. A board costs the source up to four requests.
    WHILE_TRADING = 60
    ZONE = "America/New_York"

    # A round past its last day waits for its final closes: later prices don't count for it.
    def initialize(rounds)
      @rounds = rounds.reject { |round| round.ends_on&.past? }
    end

    # Agents and index are compared at one moment, so nothing is shown until all their prices are there.
    def known?
      return @known if defined?(@known)

      @known = benchmark_quoted? && (missing.empty? || !(awaited? || LiveQuotes::Board.paused?))
    end

    # The page keeps what it shows until these prices come.
    def awaited? = @rounds.any? && LiveQuotes::Board.expected?(*missing)

    # { round id => standing }
    def standings
      return {} unless known?

      @standings ||= @rounds.to_h do |round|
        [round.id, LiveStanding.new(round: round, marks: marks.fetch(round.id, []), benchmark_price: benchmark_price)]
      end
    end

    def benchmark_price = newest_price(prices[benchmark.id])

    def newest_at = prices.each_value.reject(&:without_quote?).map(&:local_time).max.in_time_zone(ZONE)

    def stale_symbols = prices.each_value.select(&:stale?).map { |live| live.asset.symbol }

    def next_update
      return LiveQuotes::InstrumentPrice::WHEN_AWAITED if LiveQuotes::Board.expected?(*stale_symbols)

      prices.each_value.map(&:pace).min&.clamp(WHILE_TRADING..) || LiveQuotes::InstrumentPrice::WHEN_CLOSED
    end

    private

    # Most pages are opened with no price at hand, by a robot more often than not: one read settles those.
    def benchmark_quoted? = @rounds.any? && LiveQuotes::Board.read([Benchmark::SYMBOL]).any? && benchmark.present?

    def missing = prices.each_value.select(&:without_quote?).map { |live| live.asset.symbol }

    # { asset id => its newest price }
    def prices
      @prices ||= begin
        assets = [*holdings.map(&:asset), benchmark].compact.uniq(&:id)
        quotes = LiveQuotes::Board.read(assets.map(&:symbol))
        assets.to_h { |asset| [asset.id, LiveQuotes::InstrumentPrice.new(asset: asset, quote: quotes[asset.symbol])] }
      end
    end

    def benchmark
      return @benchmark if defined?(@benchmark)

      @benchmark = (Asset.find_by(symbol: Benchmark::SYMBOL) if @rounds.any?)
    end

    def holdings = @holdings ||= HoldingsService.call(rounds: @rounds)

    # { round id => marks }
    def marks
      @marks ||= Valuation.new(market: StoredMarket.new, on: Date.current).marks(holdings)
                          .map { |mark| at_newest_price(mark) }.group_by { |mark| mark.position.arena_round_id }
    end

    # Exchange rates stay those of the last close.
    def at_newest_price(mark)
      live = prices.fetch(mark.position.asset_id)
      quote = mark.quote
      return mark if mark.carried? || quote.usd_close.nil? || quote.date != live.asset.current_price_date

      price = newest_price(live).to_d
      mark.with(quote: quote.with(close: price, usd_close: quote.usd_close * price / quote.close))
    end

    # Our closes only learn of a split at night: on that day the last one stands.
    def newest_price(live) = live.ahead_of_closes? ? live.price : live.asset.current_price
  end
end
