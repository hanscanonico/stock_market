# frozen_string_literal: true

module LiveQuotes
  # A price in the currency its reader chose or most likely pays in, at the current rate or, without one, at that of the
  # last daily price.
  class ConvertedPrice
    CURRENCY = { en: "USD", fr: "EUR" }.freeze
    IN_MONEY = %w[stock etf crypto commodity].freeze
    # The rate moves less in a minute than the two digits that a converted price shows.
    RATE_FRESH_FOR = 1.minute

    attr_reader :currency

    # nil if the price is in those currencies already or isn't money, or if either is too old to go with the other.
    def self.for(live, chosen: nil)
      asset = live.asset
      currency = currency_for(asset, chosen)
      return if currency.nil? || IN_MONEY.exclude?(asset.category) || !recent?(live.price, live.date)

      pair, inverted = Assets::ForeignExchange.pair_between(from: asset.currency, to: currency)
      return if pair.nil?

      quote = Board.read([pair.asset.symbol])[pair.asset.symbol]
      return unless quote || recent?(pair.asset.current_price, pair.asset.current_price_date)

      new(price: live.price, currency: currency, pair: pair, inverted: inverted, quote: quote)
    end

    def self.currency_for(asset, chosen)
      [chosen, CURRENCY.fetch(I18n.locale)].compact.find { it != asset.currency }
    end

    def self.recent?(price, date) = price.to_f.positive? && date.present? && date >= Asset.stale_cutoff
    private_class_method :currency_for, :recent?

    def initialize(price:, currency:, pair:, inverted:, quote:)
      @price = price
      @currency = currency
      @pair = pair
      @inverted = inverted
      @quote = quote
    end

    def amount = @inverted ? @price / rate : @price * rate

    # What one unit of +base_currency+ costs in +quote_currency+. The daily price of a pair is that of the start of its
    # day, so a quote of the same day is the newer one.
    def rate = @quote&.price || @pair.asset.current_price

    def symbol = @pair.asset.symbol
    delegate :base_currency, :quote_currency, to: :@pair

    def stale?
      now = Time.current
      @quote.nil? || (@quote.stale?(now) && @quote.fetched_at < now - RATE_FRESH_FOR)
    end

    def awaited? = stale? && Board.expected?(symbol)
  end
end
