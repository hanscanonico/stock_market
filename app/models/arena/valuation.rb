# frozen_string_literal: true

module Arena
  # USD-normalized. A position without a trusted quote is carried, never zeroed: docs/adr/0015-arena-quotes.md.
  class Valuation
    Mark = Data.define(:position, :quote) do
      def usd_price = quote.usd_close || position.entry_usd_price
      def usd_value = usd_price ? position.shares * usd_price : 0.to_d
      # a frozen close is the newest price, not a carry
      def carried? = !quote.tradeable?("sell")
      def at_entry_price? = quote.usd_close.nil?

      def unrealized_pnl
        entry = position.entry_usd_price
        position.shares * (usd_price - entry) unless entry.nil? || at_entry_price?
      end
    end

    def self.sum(marks, cash:)
      marks.sum(0.to_d, &:usd_value) + (cash || 0).to_d
    end

    def initialize(market:, on:)
      @market = market
      @on = on
    end

    def marks(positions)
      quotes = Quotes.new(market: @market, on: @on).for(positions.map(&:asset).uniq(&:id))
      positions.map { |position| Mark.new(position: position, quote: quotes.fetch(position.asset_id)) }
    end

    def total(positions, cash:)
      self.class.sum(marks(positions), cash: cash)
    end
  end
end
