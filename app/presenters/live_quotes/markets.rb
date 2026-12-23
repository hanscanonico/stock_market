# frozen_string_literal: true

module LiveQuotes
  # The main markets above the home page. Coins, gold and currencies move while the stock markets are closed.
  class Markets
    SYMBOLS = {
      en: %w[^GSPC ^IXIC ^DJI BTC-USD GC=F EURUSD=X],
      fr: %w[^FCHI ^GSPC ^IXIC BTC-USD GC=F EURUSD=X]
    }.freeze

    attr_reader :prices

    def self.build = new(SYMBOLS.fetch(I18n.locale))

    def initialize(symbols)
      assets = Asset.where(symbol: symbols).where.not(current_price_date: nil).index_by(&:symbol)
      quotes = Board.read(assets.keys)
      @prices = assets.values_at(*symbols).compact.map do |asset|
        InstrumentPrice.new(asset: asset, quote: quotes[asset.symbol])
      end
    end

    delegate :any?, to: :prices

    def stale_symbols = prices.select(&:stale?).map { |price| price.asset.symbol }
    def next_update = prices.map(&:next_update).min
  end
end
