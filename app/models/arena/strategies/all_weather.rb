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
          next if values.size < window_rows

          vol = self.class.volatility(values.last(window_rows).map(&:close))
          next if vol.nil?

          { asset: asset, score: -vol } # lowest volatility = best
        end
        scored.sort_by { |pick| -pick[:score] }
      end

      # Population standard deviation of daily returns over the window, or nil if not computable.
      def self.volatility(closes)
        returns = closes.each_cons(2).map { |prev, curr| prev.zero? ? 0 : (curr - prev) / prev }
        return if returns.size < 2 # one return would pass for no volatility at all

        mean = returns.sum / returns.size
        variance = returns.sum { |ret| (ret - mean)**2 } / returns.size
        Math.sqrt(variance.to_f)
      end

      private

      def lookback
        @config.fetch(:lookback)
      end
    end
  end
end
