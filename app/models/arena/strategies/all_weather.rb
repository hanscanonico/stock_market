# frozen_string_literal: true

module Arena
  module Strategies
    # Defensive diversifier (Ray Dalio flavored): favor the calmest names by
    # holding those with the lowest recent daily-return volatility, aiming for a
    # book that holds up across regimes rather than chasing the hottest move.
    class AllWeather < Base
      def score(values_by_asset, _as_of)
        lookback = @config.fetch(:lookback, 30)

        scored = values_by_asset.filter_map do |asset, values|
          next if values.size < lookback + 1

          vol = volatility(values.last(lookback + 1).map(&:close))
          next if vol.nil?

          { asset: asset, score: -vol } # lowest volatility = best
        end
        scored.sort_by { |pick| -pick[:score] }
      end

      private

      # Standard deviation of daily returns over the window, or nil if not computable.
      def volatility(closes)
        returns = closes.each_cons(2).map { |prev, curr| prev.zero? ? 0 : (curr - prev) / prev }
        return if returns.empty?

        mean = returns.sum / returns.size
        variance = returns.sum { |ret| (ret - mean)**2 } / returns.size
        Math.sqrt(variance.to_f)
      end
    end
  end
end
