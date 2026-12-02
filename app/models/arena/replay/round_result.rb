# frozen_string_literal: true

module Arena
  module Replay
    # A replayed round once it is done with, read off its unsaved records so they can be garbage collected.
    RoundResult = Data.define(:horizon, :started_on, :ends_on, :status, :starting_cash, :cash_balance,
                              :final_value, :return_pct, :fees_paid, :trades_count, :trades, :snapshots) do
      def self.from(round)
        new(**round.attributes.symbolize_keys.slice(*members - %i[trades snapshots]),
            trades: round.trades.map { |trade| TradeResult.from(trade) },
            snapshots: round.snapshots.sort_by(&:date).map { |snapshot| [snapshot.date, snapshot.total_value] })
      end

      def settled? = status == "settled"
    end
  end
end
