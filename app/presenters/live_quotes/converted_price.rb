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
      return if IN_MONEY.exclude?(live.asset.category) || !recent?(live.price, live.date)

      currency, (pair, inverted) = currency_and_pair(live.asset.currency, chosen)
      return if pair.nil?

      quote = Board.read([pair.asset.symbol])[pair.asset.symbol]
      return unless quote || recent?(pair.asset.current_price, pair.asset.current_price_date)

      new(price: live.price, currency: currency, pair: pair, inverted: inverted, quote: quote)
    end

    # A currency we have no pair for leaves that of the language, as the settings of the chart do.
    def self.currency_and_pair(own, chosen)
      [chosen, CURRENCY.fetch(I18n.locale)].compact.without(own)
                                           .index_with { Assets::ForeignExchange.pair_between(from: own, to: it) }
                                           .compact.first
    end

    def self.recent?(price, date) = price.to_f.positive? && date.present? && date >= Asset.stale_cutoff
    private_class_method :currency_and_pair, :recent?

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
