# frozen_string_literal: true

module Arena
  # What the purchases of each strategy did in some rounds against the S&P 500, added up from PurchaseChanges.
  class StrategyOutcomesService
    include Callable

    # Only a purchase whose asset has closed again since is measured. The gap is an average, in percentage points.
    Row = Data.define(:strategy_key, :measured, :beat, :gap, :since)

    BY_STRATEGY = <<~SQL.squish
      SELECT agents.strategy_key, COUNT(*), COUNT(*) FILTER (WHERE change > benchmark), AVG(change - benchmark),
             MIN(entry_date)
      FROM changes
      JOIN arena_rounds rounds ON rounds.id = changes.arena_round_id
      JOIN arena_agents agents ON agents.id = rounds.arena_agent_id
      WHERE change IS NOT NULL AND benchmark IS NOT NULL
      GROUP BY agents.strategy_key
    SQL

    def initialize(round_ids:)
      @changes = PurchaseChanges.new(round_ids: round_ids)
    end

    def call
      @changes.rows(BY_STRATEGY).map { |values| Row.new(*values) }
    end
  end
end
