# frozen_string_literal: true

module Arena
  module Strategies
    # Holds in equal parts the assets of an Arena::Rotation that rose the most: docs/adr/0041-rotations.md.
    class Rotation < Base
      LONGEST_MONTH = 31

      def scheduled? = true

      # Coins have a bar every day, and the change is counted from the last close before the months began.
      def window_rows = (months * LONGEST_MONTH) + 1
      def bars_needed = 1
      def months_needed = months

      def due?(last, on:, since:, **) = last.nil? || rotation.due?(last, on: on, since: since)

      # { asset => its part of the whole }, nil as long as it can't compare any. A place without an asset stays in cash.
      def targets(universe, market:, on:)
        assets = universe.index_by(&:symbol)
        best = best(assets.values_at(*rotation.listed).compact, market: market, on: on)
        return if best.empty?

        refuge = assets[rotation.refuge_symbol]
        best.filter_map { |asset, change| change.negative? && rotation.refuge ? refuge : asset }
            .tally.transform_values { |places| places.to_d / top_n }
      end

      # What it falls back on only needs a price.
      def choosable(assets, market:, on:)
        refuge, others = assets.partition { |asset| asset.symbol == rotation.refuge_symbol }
        refuge + rankable(others, market: market, on: on)
      end

      def rankable(assets, market:, on:) = changes(assets, market: market, on: on).keys

      private

      def rotation = @rotation ||= Arena::Rotation.build(@config)
      def months = @config.fetch(:months)

      # [[asset, its change]], the one that rose the most first.
      def best(assets, market:, on:)
        changes(assets, market: market, on: on).sort_by { |asset, change| [-change, asset.id] }.first(top_n)
      end

      def changes(assets, market:, on:)
        market.windows(assets, on: on, rows: window_rows).transform_values { |bars| change(bars, on: on) }.compact
      end

      # In step with Arena::EarliestBacktestStartService on what a month is. Searched by halves, as a replay asks for it
      # thousands of times: the day that ends a bar's months never goes back from one bar to the next.
      def change(bars, on:)
        too_recent = bars.bsearch_index { |bar| (bar.date >> months) > on } || bars.size
        before = bars[too_recent - 1] if too_recent.positive?
        (bars.last.close / before.close) - 1 if before&.close&.positive?
      end
    end
  end
end
