# frozen_string_literal: true

module Arena
  module Strategies
    # Contrarian bounce hunter ("dogs of the week"): buy the biggest recent
    # losers, betting on mean reversion. The most negative trailing return wins.
    class DogOfWeek < Base
      def window_rows
        lookback + 1
      end

      def score(values_by_asset, _as_of)
        scored = values_by_asset.filter_map do |asset, values|
          next if values.size < lookback + 1

          closes = values.map(&:close)
          base = closes[-(lookback + 1)]
          next if base.nil? || base.zero?

          ret = (closes.last - base) / base
          { asset: asset, score: -ret } # most negative return = biggest dog = best
        end
        scored.sort_by { |pick| -pick[:score] }
      end

      private

      def lookback
        @config.fetch(:lookback, 5)
      end
    end
  end
end
