# frozen_string_literal: true

module Arena
  module Strategies
    # Momentum chaser: buy the strongest recent price performers (price-only, cheap).
    class Momentum5d < Base
      def score(values_by_asset, _as_of)
        lookback = @config.fetch(:lookback, 5)

        scored = values_by_asset.filter_map do |asset, values|
          next if values.size < lookback + 1

          closes = values.map(&:close)
          base = closes[-(lookback + 1)]
          next if base.nil? || base.zero?

          { asset: asset, score: (closes.last - base) / base }
        end
        scored.sort_by { |pick| -pick[:score] }
      end
    end
  end
end
