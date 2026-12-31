# frozen_string_literal: true

module Watchlists
  # A member's watchlist or, until it has something, what many people follow.
  class ShowPage
    IDEAS = {
      en: %w[^GSPC ^NDX AAPL NVDA MSFT AMZN TSLA BTC-USD GC=F EURUSD=X],
      fr: %w[^FCHI ^GSPC ^NDX MC.PA TTE.PA AAPL NVDA TSLA BTC-USD GC=F]
    }.freeze

    def self.build(user:) = new(user)

    def initialize(user)
      @items = user.watchlist_items.includes(:asset).order(:id).to_a
    end

    def started? = @items.any?

    def list = @list ||= LiveQuotes::PriceList.new(assets, drawn: true, yearly: true)

    # Nil for the ideas, which nobody follows yet.
    def day = (LiveQuotes::DaySummary.of(list) if started?)

    # [[price, id of the item that follows it]]
    def rows = list.prices.zip(@items.map(&:id))

    private

    def assets = started? ? @items.map(&:asset) : ideas

    def ideas
      symbols = IDEAS.fetch(I18n.locale)
      Asset.where(symbol: symbols).in_order_of(:symbol, symbols)
    end
  end
end
