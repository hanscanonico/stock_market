# frozen_string_literal: true

module Arena
  module Replay
    # Arena::RoundLedger's in-memory twin: books into an unsaved round, so every value is cast like a stored one.
    class Ledger
      attr_reader :round

      def initialize(round)
        @round = round
        @open_positions = []
      end

      delegate :started_on, to: :@round

      def open_positions
        @open_positions.dup
      end

      def cash
        (@round.cash_balance || 0).to_d
      end

      def resting_ids = @round.resting_asset_ids

      def rest(asset_ids)
        @round.resting_asset_ids = asset_ids
      end

      def track_peak(position, close) = position.raise_peak(close)

      def sell(position, price:, proceeds:, fee:, on:)
        position.assign_attributes(status: "closed", exit_price: price, exit_date: on)
        @open_positions.delete(position)
        @round.book_trade(asset: position.asset, side: "sell", shares: position.shares, price: price,
                          cash_delta: proceeds, fee: fee, executed_on: on)
      end

      def buy(asset, shares:, price:, usd_price:, cost:, fee:, weight:, on:, priced_on:)
        @open_positions << @round.positions.build(
          asset: asset, shares: shares, entry_price: price, entry_usd_price: usd_price, entry_date: on,
          entry_priced_on: priced_on, weight: weight, status: "open"
        )
        @round.book_trade(asset: asset, side: "buy", shares: shares, price: price,
                          cash_delta: -cost, fee: fee, executed_on: on)
      end

      def snapshot(on, value)
        @snapshot = @round.snapshots.build(date: on) unless @snapshot&.date == on
        @snapshot.total_value = value
      end
    end
  end
end
