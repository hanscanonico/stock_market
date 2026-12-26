# frozen_string_literal: true

module CurrencyReturns
  # Carries rows from their last closes to the current prices of the stocks and of the US dollar.
  class PricesNow
    # Nil when the page stays on the closes. Those followed are the rate and the first +rows+.
    def self.build(rows:, currency:, closing_rate:, session_date:)
      pair, inverted = Assets::ForeignExchange.pair_between(from: "USD", to: currency)
      return unless pair && closing_rate

      prices = GroupReturns::PricesNow.build(rows: [pair.asset, *rows], session_date: session_date)
      new(prices: prices, closing_rate: closing_rate, pair: pair.asset, inverted: inverted) if prices
    end

    def initialize(prices:, closing_rate:, pair:, inverted:)
      @prices = prices
      @closing_rate = closing_rate
      @pair = pair
      @inverted = inverted
    end

    delegate :price_of, :common_close, :complete?, :stale_symbols, :next_update, to: :@prices

    # What one US dollar is worth now, if we know it.
    def quoted_rate
      quoted = price_of(@pair.symbol)&.price&.to_f
      @inverted && quoted ? 1 / quoted : quoted
    end

    # A stock that stays on its close stays at the rate of that day too.
    def carried(row)
      dollars = price_of(row.symbol)&.price&.to_f
      return row unless dollars

      growth = dollars / (row.price / @closing_rate)
      returns = row.returns.transform_values { |change| grown(change, growth) if change }
      row.with(price: dollars * rate, returns: returns)
    end

    private

    def rate = quoted_rate || @closing_rate

    def grown(change, growth)
      change.with(converted: carry(change.converted, growth * rate / @closing_rate),
                  dollars: carry(change.dollars, growth))
    end

    def carry(percent, growth) = ((100 + percent) * growth) - 100
  end
end
