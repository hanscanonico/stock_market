# frozen_string_literal: true

module Arena
  # What some rounds bought, by how many strategies bought the same asset on the same day.
  class PurchaseAgreementService
    include Callable

    # A case is an asset bought on a day. It counts once, at the average of its purchases, however many there were.
    Row = Data.define(:models, :cases, :beat, :change, :benchmark) do
      def beat_pct = beat * 100.0 / cases
    end

    BY_MODELS = <<~SQL.squish
      SELECT models, COUNT(*), COUNT(*) FILTER (WHERE change > benchmark), AVG(change), AVG(benchmark)
      FROM (
        SELECT COUNT(DISTINCT agents.strategy_key) AS models,
               AVG(change) FILTER (WHERE benchmark IS NOT NULL) AS change,
               AVG(benchmark) FILTER (WHERE change IS NOT NULL) AS benchmark
        FROM changes
        JOIN arena_rounds rounds ON rounds.id = changes.arena_round_id
        JOIN arena_agents agents ON agents.id = rounds.arena_agent_id
        GROUP BY changes.asset_id, changes.entry_date
        HAVING COUNT(change - benchmark) > 0
      ) cases
      GROUP BY models
      ORDER BY models
    SQL

    def initialize(round_ids:)
      @changes = PurchaseChanges.new(round_ids: round_ids)
    end

    def call
      @changes.rows(BY_MODELS).map { |values| Row.new(*values) }
    end
  end
end
