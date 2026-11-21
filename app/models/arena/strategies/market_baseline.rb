# frozen_string_literal: true

module Arena
  module Strategies
    # Passive benchmark: latest volume stands in for size, giving a deterministic, fully invested book
    # for the leaderboard to beat.
    class MarketBaseline < Base
      def window_rows
        1
      end

      def score(values_by_asset, _as_of)
        scored = values_by_asset.filter_map do |asset, values|
          last = values.last
          next if last.nil? || last.volume.nil?

          { asset: asset, score: last.volume.to_i }
        end
        scored.sort_by { |pick| -pick[:score] }
      end
    end
  end
end
