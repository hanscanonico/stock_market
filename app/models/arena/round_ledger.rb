# frozen_string_literal: true

module Arena
  # The live engine's ledger: writes the round's rows. Callers hold the round lock (docs/adr/0003).
  class RoundLedger
    attr_reader :round

    def initialize(round)
      @round = round
    end

    def open_positions
      @round.positions.status_open.includes(:asset).order(:id).to_a # cash rounds per trade, so sell order counts
    end

    def cash
      (@round.cash_balance || 0).to_d
    end

    def sell(position, price:, proceeds:, fee:, on:)
      position.update!(status: "closed", exit_price: price, exit_date: on)
      @round.record_trade!(asset: position.asset, side: "sell", shares: position.shares, price: price,
                           cash_delta: proceeds, fee: fee, executed_on: on)
    end

    def buy(asset, shares:, price:, usd_price:, cost:, fee:, weight:, on:)
      @round.positions.create!(asset: asset, shares: shares, entry_price: price, entry_usd_price: usd_price,
                               entry_date: on, weight: weight, status: "open")
      @round.record_trade!(asset: asset, side: "buy", shares: shares, price: price,
                           cash_delta: -cost, fee: fee, executed_on: on)
    end
  end
end
