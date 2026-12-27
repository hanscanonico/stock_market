# frozen_string_literal: true

module Arena
  module Strategies
    # Ranks by an Arena::Decision, made earlier and outside the round lock. A subclass says which: #ranked_ids.
    class Decided < Base
      # #score only reads the universe's assets.
      def window_rows
        0
      end

      def score(values_by_asset, as_of)
        by_id = values_by_asset.keys.index_by(&:id)
        ranked_ids(as_of).filter_map { |id| by_id[id] }
                         .each_with_index.map { |asset, i| { asset: asset, score: -i } }
      end
    end
  end
end
