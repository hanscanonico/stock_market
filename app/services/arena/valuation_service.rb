# frozen_string_literal: true

module Arena
  class ValuationService
    include Callable

    def initialize(round:, on:)
      @round = round
      @on = on
    end

    def call
      Valuation.new(market: StoredMarket.new, on: @on)
               .total(HoldingsService.call(round: @round), cash: @round.cash_balance)
    end
  end
end
