# frozen_string_literal: true

module Arena
  module Replay
    # A replay's books: its rounds in order (the last one may still be open) and the skipped trades by reason.
    # +even_split+ and +untouched+ are what it is compared with, whichever the strategy has.
    class Run
      attr_reader :rounds, :skips, :data_through, :even_split, :untouched, :late_starts, :late_assets, :ready_on

      def initialize(rounds:, skips:, data_through:, late_starts:, late_assets: [], ready_on: nil, even_split: nil,
                     untouched: nil)
        @rounds = rounds
        @skips = skips
        @data_through = data_through
        @even_split = even_split
        @untouched = untouched
        @late_starts = late_starts
        @late_assets = late_assets
        @ready_on = ready_on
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
