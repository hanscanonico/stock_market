# frozen_string_literal: true

module Arena
  module Strategies
    # Ranks by the agent's Arena::Decision for the day; the API call happens earlier, outside the round lock.
    class Claude < Base
      def model
        @config.fetch(:model)
      end

      # The ranking comes from the stored decision; #score only reads the universe's assets.
      def window_rows
        0
      end

      def score(values_by_asset, as_of)
        by_id = values_by_asset.keys.index_by(&:id)
        ranked_ids(as_of).filter_map { |id| by_id[id] }
                         .each_with_index.map { |asset, i| { asset: asset, score: -i } }
      end

      private

      # Without a succeeded decision the ranking is the current book, so the rebalance plan holds:
      # an empty ranking would sell everything.
      def ranked_ids(as_of)
        decision = @agent.decisions.status_succeeded.find_by(as_of: as_of)
        return decision.pick_asset_ids if decision

        round = @agent.current_round
        round ? round.positions.status_open.pluck(:asset_id) : []
      end
    end
  end
end
