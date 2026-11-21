# frozen_string_literal: true

module Arena
  module Strategies
    # Mean reversion: buy the most oversold assets (lowest RSI under a threshold).
    # Keeps the full window: Wilder smoothing carries its warmup, so a shorter one would change rankings.
    class OversoldRsi < Base
      def score(values_by_asset, _as_of)
        period = @config.fetch(:rsi_period, 14)
        max_rsi = @config.fetch(:max_rsi, 35)

        scored = values_by_asset.filter_map do |asset, values|
          next if values.size < period + 5

          rsi = Indicators::SeriesResolverService.call(
            asset_values: values, kind: "rsi", period: period
          ).compact.last
          next if rsi.nil? || rsi > max_rsi

          { asset: asset, score: -rsi } # lower RSI = more oversold = better
        end
        scored.sort_by { |pick| -pick[:score] }
      end
    end
  end
end
