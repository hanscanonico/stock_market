# frozen_string_literal: true

# A round opened late was ranked alone, so it always came first. Only cohorts holding such a round change.
class RankArenaRoundsThatEndTogether < ActiveRecord::Migration[8.1]
  def up
    rerank(partition: "horizon, ends_on", by: "COALESCE(return_pct - benchmark_return_pct, return_pct)")
  end

  def down
    rerank(partition: "horizon, started_on", by: "return_pct")
  end

  private

  def rerank(partition:, by:)
    execute <<~SQL.squish
      WITH mixed AS (
        SELECT horizon, ends_on FROM arena_rounds WHERE status = 'settled' AND ends_on IS NOT NULL
        GROUP BY horizon, ends_on HAVING COUNT(DISTINCT started_on) > 1
      ), ranked AS (
        SELECT arena_rounds.id, ROW_NUMBER() OVER (PARTITION BY #{partition} ORDER BY #{by} DESC, arena_rounds.id) AS place
        FROM arena_rounds JOIN mixed USING (horizon, ends_on)
        WHERE arena_rounds.status = 'settled'
      )
      UPDATE arena_rounds SET rank = ranked.place FROM ranked WHERE arena_rounds.id = ranked.id
    SQL
  end
end
