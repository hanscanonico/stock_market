# frozen_string_literal: true

module LiveQuotes
  # A dollar price in euros, at the current rate or, without one, at that of the last daily price.
  class EuroPrice
    PAIR = "EURUSD=X"
    IN_DOLLARS = %w[stock etf crypto commodity].freeze

    # nil if the price isn't in dollars, or if either is too old to go with the other.
    def self.for(live)
      return unless live.asset.currency == "USD" && IN_DOLLARS.include?(live.asset.category) && recent?(live)

      pair = Asset.find_by(symbol: PAIR) or return
      rate = InstrumentPrice.new(asset: pair, quote: Board.read([PAIR])[PAIR])
      new(live.price, rate) if recent?(rate)
    end

    def self.recent?(live) = live.price.to_f.positive? && live.date.present? && live.date >= Asset.stale_cutoff
    private_class_method :recent?

    def initialize(dollars, rate)
      @dollars = dollars
      @rate = rate
    end

    delegate :stale?, to: :@rate

    def amount = @dollars / dollars_per_euro
    def dollars_per_euro = @rate.price
    def awaited? = stale? && Board.expected?(PAIR)
  end
end
