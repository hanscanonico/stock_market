# frozen_string_literal: true

module Arena
  # Open rounds and the S&P 500 at their newest prices, for display only. See docs/adr/0029-arena-current-values.md.
  class LiveStandings
    def initialize(rounds)
      @rounds = rounds
      @prices = LivePrices.new { holdings.map(&:asset) }
    end

    delegate :newest_at, :fetched_at, :quoted_at, to: :@prices

    def known? = @rounds.any? && @prices.known?
    def awaited? = @rounds.any? && @prices.awaited?
    def stale_symbols = @rounds.any? ? @prices.stale_symbols : []
    def next_update = @rounds.any? ? @prices.next_update : LiveQuotes::InstrumentPrice::WHEN_CLOSED

    # { round id => standing }
    def standings
      return {} unless known?

      @standings ||= @rounds.to_h do |round|
        [round.id, LiveStanding.new(round: round, marks: marks.fetch(round.id, []), benchmark_price: benchmark_price)]
      end
    end

    def benchmark_price = @prices.newest(@prices.benchmark.id)

    private

    def holdings = @holdings ||= HoldingsService.call(rounds: @rounds)

    # { round id => marks }
    def marks
      @marks ||= Valuation.new(market: StoredMarket.new, on: Date.current).marks(holdings)
                          .map { |mark| at_newest_price(mark) }.group_by { |mark| mark.position.arena_round_id }
    end

    # Exchange rates stay those of the last close.
    def at_newest_price(mark)
      asset = mark.position.asset
      quote = mark.quote
      return mark if mark.carried? || quote.usd_close.nil? || quote.date != asset.current_price_date

      price = @prices.newest(asset.id).to_d
      mark.with(quote: quote.with(close: price, usd_close: quote.usd_close * price / quote.close))
    end
  end
end
