# frozen_string_literal: true

module Arena
  module Strategies
    # Holds a Mix, brought back to its percentages on schedule: docs/adr/0040-fixed-mixes.md.
    class FixedMix < Base
      delegate :due?, to: :mix

      def scheduled? = true
      def top_n = mix.parts.size

      # The bars an asset needs before UniverseService lets it be bought.
      def window_rows = 2

      # { asset => its part of the whole }. An asset that can't be traded any more leaves its part in cash.
      def targets(universe)
        assets = universe.index_by(&:symbol)
        mix.parts.to_h { |part| [assets[part.symbol], part.size / 100] }.except(nil)
      end

      private

      def mix = @mix ||= Mix.build(@config)
    end
  end
end
