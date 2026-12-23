# frozen_string_literal: true

module Arena
  # What the purchases of each strategy did in some rounds against the S&P 500, added up from PurchaseChanges.
  class StrategyOutcomesService
    include Callable
    include CachedRead

    # Only a purchase whose asset has closed again since is measured, and once however many rounds repeat it over the
    # same days: strategies repeat theirs unequally. The gap is an average, in percentage points.
    Row = Data.define(:strategy_key, :measured, :beat, :gap, :since)

    BY_STRATEGY = <<~SQL.squish
      SELECT strategy_key, COUNT(*), COUNT(*) FILTER (WHERE change > benchmark), AVG(change - benchmark), MIN(bought_on)
      FROM (
        SELECT agents.strategy_key, change, benchmark, MIN(entry_date) AS bought_on
        FROM changes
        JOIN arena_rounds rounds ON rounds.id = changes.arena_round_id
        JOIN arena_agents agents ON agents.id = rounds.arena_agent_id
        WHERE change IS NOT NULL AND benchmark IS NOT NULL
        GROUP BY agents.strategy_key, asset_id, measured_from, measured_to, change, benchmark
      ) purchases
      GROUP BY strategy_key
    SQL

    # A round's updated_at moves with each of its trades and when it settles.
    def initialize(rounds:)
      @rounds = rounds.order(:id).pluck(:id, :updated_at)
    end

    def call
      cache_read("arena/strategy_outcomes", Asset.maximum(:last_synced_at)&.to_f, @rounds) do
        PurchaseChanges.new(round_ids: @rounds.map(&:first)).rows(BY_STRATEGY).map { |values| Row.new(*values) }
      end
    end
  end
end
