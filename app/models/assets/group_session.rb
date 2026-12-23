# frozen_string_literal: true

module Assets
  # The stocks of a group that still trade, at the newest session they have all closed.
  class GroupSession
    include SessionMonths

    # A stock further behind the others has stopped trading, or its prices have stopped coming.
    MAX_LAG = 5

    def initialize(symbols)
      @symbols = symbols
    end

    def stocks
      @stocks ||= begin
        priced = Asset.where(symbol: @symbols).where.not(current_price_date: nil).to_a
        newest = priced.map(&:current_price_date).max
        priced.select { |stock| stock.current_price_date >= newest - MAX_LAG }
      end
    end

    def date = @date ||= stocks.map(&:current_price_date).min
  end
end
