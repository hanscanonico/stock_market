# frozen_string_literal: true

module Arena
  module Strategies
    # Ray Dalio flavored: holds the names with the lowest recent daily-return volatility.
    class AllWeather < Base
      def window_rows
        lookback + 1
      end

      def score(values_by_asset, _as_of)
        scored = values_by_asset.filter_map do |asset, values|
          next if values.size < lookback + 1

          vol = self.class.volatility(values.last(lookback + 1).map(&:close))
          next if vol.nil?

          { asset: asset, score: -vol } # lowest volatility = best
        end
        scored.sort_by { |pick| -pick[:score] }
      end

      # Population standard deviation of daily returns over the window, or nil if not computable.
      def self.volatility(closes)
        returns = closes.each_cons(2).map { |prev, curr| prev.zero? ? 0 : (curr - prev) / prev }
        return if returns.empty?

        mean = returns.sum / returns.size
        variance = returns.sum { |ret| (ret - mean)**2 } / returns.size
        Math.sqrt(variance.to_f)
      end

      private

      def lookback
        @config.fetch(:lookback, 30)
      end
    end
  end
end
