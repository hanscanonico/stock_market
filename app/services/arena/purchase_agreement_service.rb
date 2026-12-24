# frozen_string_literal: true

module Arena
  # What some rounds bought, by how many strategies held the asset once the day's trades were done.
  class PurchaseAgreementService
    include Callable

    # A case is an asset bought on a day. It counts once, at the average of its purchases, however many there were.
    Row = Data.define(:models, :cases, :beat, :change, :benchmark) do
      def beat_pct = beat * 100.0 / cases
    end

    BY_MODELS = <<~SQL.squish
      SELECT models, COUNT(*), COUNT(*) FILTER (WHERE change > benchmark), AVG(change), AVG(benchmark)
      FROM (
        SELECT cases.change, cases.benchmark, COUNT(DISTINCT agents.strategy_key) AS models
        FROM (
          SELECT asset_id, entry_date AS day, AVG(change) FILTER (WHERE benchmark IS NOT NULL) AS change,
                 AVG(benchmark) FILTER (WHERE change IS NOT NULL) AS benchmark
          FROM changes
          GROUP BY asset_id, entry_date
          HAVING COUNT(change - benchmark) > 0
        ) cases
        JOIN changes held ON held.asset_id = cases.asset_id AND held.entry_date <= day AND held.out_on > day
        JOIN arena_rounds rounds ON rounds.id = held.arena_round_id
        JOIN arena_agents agents ON agents.id = rounds.arena_agent_id
        GROUP BY cases.asset_id, day, cases.change, cases.benchmark
      ) counted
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
