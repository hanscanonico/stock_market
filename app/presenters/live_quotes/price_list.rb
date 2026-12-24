# frozen_string_literal: true

module LiveQuotes
  # The newest prices of several assets, read and asked for together. Those after MOST keep their daily close.
  class PriceList
    MOST = 40
    # Seconds. A list costs the source up to two requests.
    WHILE_TRADING = 30

    attr_reader :prices, :symbols, :extended_hours

    # Without +extended_hours+, for figures that only follow the session.
    def initialize(assets, live: true, extended_hours: true)
      @symbols = live ? assets.first(MOST).map(&:symbol) : []
      @extended_hours = extended_hours
      quotes = Board.read(symbols)
      @prices = assets.map do |asset|
        InstrumentPrice.new(asset: asset, quote: quotes[asset.symbol], extended_hours: extended_hours)
      end
    end

    delegate :any?, to: :prices

    def price_of(asset) = prices.find { |price| price.asset == asset }

    def stale_symbols = followed.select(&:stale?).map { |price| price.asset.symbol }

    # While a quote is on its way, rows without one are left out: the page keeps what it shows until it comes.
    def known_prices
      awaited, known = followed.partition(&:without_quote?)
      Board.expected?(*awaited.map { |price| price.asset.symbol }) ? known : followed
    end

    def next_update
      return InstrumentPrice::WHEN_AWAITED if Board.expected?(*stale_symbols)

      followed.map(&:pace).min&.clamp(fastest..)
    end

    private

    def fastest = WHILE_TRADING
    def followed = prices.first(symbols.size)
  end
end
