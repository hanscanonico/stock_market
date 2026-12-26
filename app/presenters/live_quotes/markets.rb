# frozen_string_literal: true

module LiveQuotes
  # The main markets above the home page. Coins, gold and currencies move while the stock markets are closed.
  class Markets < PriceList
    SYMBOLS = {
      en: %w[^GSPC ^IXIC ^DJI BTC-USD GC=F EURUSD=X],
      fr: %w[^FCHI ^GSPC ^IXIC BTC-USD GC=F EURUSD=X]
    }.freeze

    def self.build(paused: false) = of(SYMBOLS.fetch(I18n.locale), paused: paused)
    def self.of_every_language = of(SYMBOLS.values.flatten.uniq)

    def self.of(symbols, **)
      assets = Asset.where(symbol: symbols).where.not(current_price_date: nil).index_by(&:symbol)
      new(assets.values_at(*symbols).compact, **)
    end
    private_class_method :of

    # Once +paused+, live and delayed prices are the same to their reader.
    def initialize(assets, paused: false)
      super(assets, drawn: true)
      @paused = paused
    end

    # A price in the state of most of them, for the strip to give that state once.
    def typical
      return @typical if defined?(@typical)

      shared = self.class.shared_by_most(prices.map { |price| state_of(price) })
      @typical = shared && prices.find { |price| state_of(price) == shared }
    end

    def typical?(price) = typical.present? && state_of(price) == state_of(typical)

    private

    def fastest = InstrumentPrice::WHILE_TRADING

    def state_of(price)
      return (@paused ? :paused : price.status) if price.moving?

      price.closed_on unless price.extended_today&.futures?
    end
  end
end
