# frozen_string_literal: true

module LiveQuotes
  # The main markets above the home page. Coins, gold and currencies move while the stock markets are closed.
  class Markets < PriceList
    SYMBOLS = {
      en: %w[^GSPC ^IXIC ^DJI BTC-USD GC=F EURUSD=X],
      fr: %w[^FCHI ^GSPC ^IXIC BTC-USD GC=F EURUSD=X]
    }.freeze

    def self.build = of(SYMBOLS.fetch(I18n.locale))
    def self.of_every_language = of(SYMBOLS.values.flatten.uniq)

    def self.of(symbols)
      assets = Asset.where(symbol: symbols).where.not(current_price_date: nil).index_by(&:symbol)
      new(assets.values_at(*symbols).compact)
    end
    private_class_method :of

    def initialize(assets) = super(assets, drawn: true)

    private

    def fastest = InstrumentPrice::WHILE_TRADING
  end
end
