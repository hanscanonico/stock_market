# frozen_string_literal: true

module Arena
  module Strategies
    # Trend breakout: buy assets whose latest close has pushed above the upper
    # Bollinger band, ranked by how decisively (relative distance above the band).
    class BollingerBreakout < Base
      def score(values_by_asset, _as_of)
        period = @config.fetch(:bb_period, 20)

        scored = values_by_asset.filter_map do |asset, values|
          next if values.size < period + 1

          upper = Indicators::SeriesResolverService.call(
            asset_values: values, kind: "bollinger_bands", period: period, output: "upper"
          ).compact.last
          close = values.last.close
          next if upper.nil? || upper.zero? || close <= upper

          { asset: asset, score: (close - upper) / upper } # further above band = stronger breakout
        end
        scored.sort_by { |pick| -pick[:score] }
      end
    end
  end
end
