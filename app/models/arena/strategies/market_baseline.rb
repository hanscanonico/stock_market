# frozen_string_literal: true

module Arena
  module Strategies
    # The "stay invested" benchmark (Mr. Market): no timing, no edge — just hold a
    # broad equal-weight basket of the most heavily traded names as a size proxy.
    # Ranking by latest volume is deterministic and keeps the book fully invested,
    # giving the leaderboard a passive baseline to beat.
    class MarketBaseline < Base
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
