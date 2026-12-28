# frozen_string_literal: true

module Arena
  module Strategies
    # Holds a Mix, brought back to its percentages on schedule: docs/adr/0040-fixed-mixes.md.
    class FixedMix < Base
      def scheduled? = true
      def top_n = mix.parts.size

      # The bars an asset needs before UniverseService lets it be bought.
      def window_rows = 2

      # Also as soon as a part that was missing has a price.
      def due?(last, on:, held:, universe:, **)
        mix.due?(last, on: on) || (universe - held).any?
      end

      # { asset => its part of the whole }. An asset that can't be traded any more leaves its part in cash.
      def targets(universe, **)
        assets = universe.index_by(&:symbol)
        mix.parts.to_h { |part| [assets[part.symbol], part.size / 100] }.except(nil)
      end

      private

      def mix = @mix ||= Mix.build(@config)
    end
  end
end
