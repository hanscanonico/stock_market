# frozen_string_literal: true

module Arena
  module Strategies
    # Trend breakout: buy assets whose latest close has pushed above the upper
    # Bollinger band, ranked by how decisively (relative distance above the band).
    class BollingerBreakout < Base
      # The band at the last close reads exactly bb_period closes, so earlier rows cannot move it.
      def window_rows
        period + 1
      end

      def score(values_by_asset, _as_of)
        scored = values_by_asset.filter_map do |asset, values|
          next if values.size < window_rows

          upper = Indicators::SeriesResolverService.call(
            asset_values: values, kind: "bollinger_bands", period: period, output: "upper"
          ).compact.last
          close = values.last.close
          next if upper.nil? || upper.zero? || close <= upper

          { asset: asset, score: (close - upper) / upper } # further above band = stronger breakout
        end
        scored.sort_by { |pick| -pick[:score] }
      end

      private

      def period
        @config.fetch(:bb_period, 20)
      end
    end
  end
end
