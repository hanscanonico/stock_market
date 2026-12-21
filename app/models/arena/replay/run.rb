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

      def equity
        EquityCurve.chain(rounds)
      end
    end
  end
end
