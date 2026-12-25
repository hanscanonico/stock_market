# frozen_string_literal: true

module LiveQuotes
  # The index at the end of the header's links, on the pages that don't open on its price.
  class HeaderIndex < PriceList
    SYMBOLS = { en: "^GSPC", fr: "^FCHI" }.freeze
    EXCHANGES = { en: NewYorkSession, fr: ParisSession }.freeze
    # On most pages of the site, so asked for less often than the source would allow.
    FRESH_FOR = 50.seconds

    def self.symbol = SYMBOLS.fetch(I18n.locale)
    def self.build = new(Asset.where(symbol: symbol).where.not(current_price_date: nil).to_a)

    def stale_symbols = followed.any? { it.fetched_within?(FRESH_FOR) } ? [] : super
    def session_open? = EXCHANGES.fetch(I18n.locale).current_or_next&.open?

    private

    def fastest = InstrumentPrice::WHILE_TRADING * 4
  end
end
