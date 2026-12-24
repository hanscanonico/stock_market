# frozen_string_literal: true

module LiveQuotes
  # The main markets above the home page. Coins, gold and currencies move while the stock markets are closed.
  class Markets < PriceList
    SYMBOLS = {
      en: %w[^GSPC ^IXIC ^DJI BTC-USD GC=F EURUSD=X],
      fr: %w[^FCHI ^GSPC ^IXIC BTC-USD GC=F EURUSD=X]
    }.freeze

    def self.build
      symbols = SYMBOLS.fetch(I18n.locale)
      assets = Asset.where(symbol: symbols).where.not(current_price_date: nil).index_by(&:symbol)
      new(assets.values_at(*symbols).compact, drawn: true)
    end

    private

    def fastest = InstrumentPrice::WHILE_TRADING
  end
end
