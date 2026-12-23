# frozen_string_literal: true

# Until November 23, an Arena run mostly traded at the closes of the session before its date, and SPY was
# measured from the date itself. See docs/adr/0019-arena-benchmark.md.
class MeasureTheArenaIndexOverPricedDays < ActiveRecord::Migration[8.1]
  DATED_RIGHT_SINCE = "DATE '2026-11-23'"

  def up
    measure(from: priced("rounds.started_on"), to: priced("closings.closed_on"))
    rerank
  end

  def down
    measure(from: "rounds.started_on", to: "closings.closed_on")
    rerank
  end

  private

  def priced(date) = "CASE WHEN #{date} < #{DATED_RIGHT_SINCE} THEN #{date} - 1 ELSE #{date} END"

  def measure(from:, to:)
    execute <<~SQL.squish
      WITH closings AS (
        SELECT arena_round_id, MAX(date) AS closed_on FROM arena_snapshots GROUP BY arena_round_id
      ), measured AS (
        SELECT rounds.id, (#{close_on(to)}) / (#{close_on(from)}) * 100 - 100 AS return_pct
        FROM arena_rounds rounds JOIN closings ON closings.arena_round_id = rounds.id
        WHERE rounds.status = 'settled' AND rounds.started_on < #{DATED_RIGHT_SINCE}
          AND rounds.benchmark_return_pct IS NOT NULL
      )
      UPDATE arena_rounds SET benchmark_return_pct = measured.return_pct, updated_at = CURRENT_TIMESTAMP
      FROM measured WHERE measured.id = arena_rounds.id AND measured.return_pct IS NOT NULL
        AND arena_rounds.benchmark_return_pct <> ROUND(measured.return_pct, 4)
    SQL
  end

  def close_on(date)
    <<~SQL.squish
      SELECT bars.close FROM asset_values bars JOIN assets ON assets.id = bars.asset_id
      WHERE assets.symbol = 'SPY' AND bars.close > 0 AND bars.date <= #{date} ORDER BY bars.date DESC LIMIT 1
    SQL
  end

  def rerank
    execute <<~SQL.squish
      WITH ranked AS (
        SELECT id, ROW_NUMBER() OVER (
          PARTITION BY horizon, ends_on ORDER BY COALESCE(return_pct - benchmark_return_pct, return_pct) DESC, id
        ) AS place
        FROM arena_rounds
        WHERE status = 'settled' AND (horizon, ends_on) IN (
          SELECT horizon, ends_on FROM arena_rounds WHERE status = 'settled' AND started_on < #{DATED_RIGHT_SINCE}
        )
      )
      UPDATE arena_rounds SET rank = ranked.place FROM ranked
      WHERE ranked.id = arena_rounds.id AND arena_rounds.rank IS NOT NULL AND arena_rounds.rank <> ranked.place
    SQL
  end
end
