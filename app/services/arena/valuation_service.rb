# frozen_string_literal: true

module Arena
  class ValuationService
    include Callable

    def initialize(round:, on:)
      @round = round
      @on = on
    end

    def call
      positions = @round.positions.status_open.includes(:asset).to_a
      Valuation.new(market: StoredMarket.new, on: @on).total(positions, cash: @round.cash_balance)
    end
  end
end
