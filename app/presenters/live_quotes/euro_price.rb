# frozen_string_literal: true

module LiveQuotes
  # A dollar price in euros, at the current rate or, without one, at that of the last daily price.
  class EuroPrice
    PAIR = "EURUSD=X"
    IN_DOLLARS = %w[stock etf crypto commodity].freeze
    # The rate moves less in a minute than the two digits that a price in euros shows.
    RATE_FRESH_FOR = 1.minute

    # nil if the price isn't in dollars, or if either is too old to go with the other.
    def self.for(live)
      return unless live.asset.currency == "USD" && IN_DOLLARS.include?(live.asset.category)
      return unless recent?(live.price, live.date)

      pair = Asset.find_by(symbol: PAIR) or return
      quote = Board.read([PAIR])[PAIR]
      new(live.price, pair.current_price, quote) if quote || recent?(pair.current_price, pair.current_price_date)
    end

    def self.recent?(price, date) = price.to_f.positive? && date.present? && date >= Asset.stale_cutoff
    private_class_method :recent?

    def initialize(dollars, daily_rate, quote)
      @dollars = dollars
      @daily_rate = daily_rate
      @quote = quote
    end

    def amount = @dollars / dollars_per_euro

    # The daily price of a pair is that of the start of its day, so a quote of the same day is the newer one.
    def dollars_per_euro = @quote&.price || @daily_rate

    def stale?
      now = Time.current
      @quote.nil? || (@quote.stale?(now) && @quote.fetched_at < now - RATE_FRESH_FOR)
    end

    def awaited? = stale? && Board.expected?(PAIR)
  end
end
