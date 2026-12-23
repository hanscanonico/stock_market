# frozen_string_literal: true

module Arena
  # The live engine's ledger: writes the round's rows. Callers hold the round lock (docs/adr/0003).
  class RoundLedger
    attr_reader :round

    def initialize(round)
      @round = round
    end

    def open_positions
      HoldingsService.call(round: @round)
    end

    def cash
      (@round.cash_balance || 0).to_d
    end

    # Assets sold at a limit, not to be bought back yet: docs/adr/0025-exit-limits.md.
    def resting_ids = @round.resting_asset_ids

    def rest(asset_ids)
      @round.update!(resting_asset_ids: asset_ids) unless asset_ids == resting_ids
    end

    # Writes the peak alone: the shares and entry price in memory may be restated (docs/adr/0024).
    def track_peak(position, close)
      position.raise_peak(close)
      position.update_columns(peak_ratio: position.peak_ratio) if position.peak_ratio_changed?
    end

    def sell(position, price:, proceeds:, fee:, on:)
      position.update!(status: "closed", exit_price: price, exit_date: on)
      @round.record_trade!(asset: position.asset, side: "sell", shares: position.shares, price: price,
                           cash_delta: proceeds, fee: fee, executed_on: on)
    end

    def buy(asset, shares:, price:, usd_price:, cost:, fee:, weight:, on:, priced_on:)
      @round.positions.create!(asset: asset, shares: shares, entry_price: price, entry_usd_price: usd_price,
                               entry_date: on, entry_priced_on: priced_on, weight: weight, status: "open")
      @round.record_trade!(asset: asset, side: "buy", shares: shares, price: price,
                           cash_delta: -cost, fee: fee, executed_on: on)
    end
  end
end
