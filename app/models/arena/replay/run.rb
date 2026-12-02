# frozen_string_literal: true

module Arena
  module Replay
    # A replay's books: its rounds in order (the last one may still be open) and the skipped trades by reason.
    class Run
      attr_reader :rounds, :skips, :data_through

      def initialize(rounds:, skips:, data_through:)
        @rounds = rounds
        @skips = skips
        @data_through = data_through
      end

      def settled_rounds
        rounds.select(&:settled?)
      end

      # What one stake became, rolled from round to round: each round's daily value times the settled rounds'
      # growth before it. On a roll day the new round's opening value wins.
      def equity
        growth = 1.to_d
        rounds.each_with_object({}) do |round, points|
          round.snapshots.each { |date, value| points[date] = growth * value }
          growth *= round.final_value / round.starting_cash if round.settled?
        end.to_a
      end
    end
  end
end
