# frozen_string_literal: true

module LiveQuotes
  # The index at the end of the header's links, on the pages that don't open on its price.
  class HeaderIndex < PriceList
    SYMBOLS = { en: "^GSPC", fr: "^FCHI" }.freeze

    def self.symbol = SYMBOLS.fetch(I18n.locale)
    def self.build = new(Asset.where(symbol: symbol).where.not(current_price_date: nil).to_a)

    private

    def fastest = InstrumentPrice::WHILE_TRADING * 4
  end
end
