# frozen_string_literal: true

module Arena
  module Strategies
    # Follows the decision that the model made for the day: docs/adr/0005-claude-arena-decisions.md.
    class Claude < Decided
      def model
        @config.fetch(:model)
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
