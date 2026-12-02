# frozen_string_literal: true

module Arena
  module Replay
    # Arena::RoundLedger's in-memory twin: books into an unsaved round, so every value is cast like a stored one.
    class Ledger
      attr_reader :round

      def initialize(round)
        @round = round
      end

      delegate :started_on, to: :@round

      def open_positions
        @round.positions.select(&:status_open?)
      end

      def cash
        (@round.cash_balance || 0).to_d
      end

      def sell(position, price:, proceeds:, fee:, on:)
        position.assign_attributes(status: "closed", exit_price: price, exit_date: on)
        @round.book_trade(asset: position.asset, side: "sell", shares: position.shares, price: price,
                          cash_delta: proceeds, fee: fee, executed_on: on)
      end

      def buy(asset, shares:, price:, usd_price:, cost:, fee:, weight:, on:)
        @round.positions.build(asset: asset, shares: shares, entry_price: price, entry_usd_price: usd_price,
                               entry_date: on, weight: weight, status: "open")
        @round.book_trade(asset: asset, side: "buy", shares: shares, price: price,
                          cash_delta: -cost, fee: fee, executed_on: on)
      end

      def snapshot(on, value)
        snapshot = @round.snapshots.find { |existing| existing.date == on } || @round.snapshots.build(date: on)
        snapshot.total_value = value
      end
    end
  end
end
