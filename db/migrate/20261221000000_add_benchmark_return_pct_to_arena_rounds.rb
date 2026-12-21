# frozen_string_literal: true

# Settled rounds get the S&P 500 (SPY) return over their own days, from the closes stored today.
class AddBenchmarkReturnPctToArenaRounds < ActiveRecord::Migration[8.1]
  def up
    add_column :arena_rounds, :benchmark_return_pct, :decimal, precision: 12, scale: 4

    execute <<~SQL.squish
      WITH spy AS (
        SELECT asset_values.date, asset_values.close FROM asset_values
        JOIN assets ON assets.id = asset_values.asset_id
        WHERE assets.symbol = 'SPY' AND asset_values.close > 0
      ), windows AS (
        SELECT arena_rounds.id, arena_rounds.started_on, MAX(arena_snapshots.date) AS settled_on
        FROM arena_rounds JOIN arena_snapshots ON arena_snapshots.arena_round_id = arena_rounds.id
        WHERE arena_rounds.status = 'settled'
        GROUP BY arena_rounds.id
      )
      UPDATE arena_rounds
      SET benchmark_return_pct = ROUND((closing.close - opening.close) / opening.close * 100, 4)
      FROM windows
      CROSS JOIN LATERAL (SELECT close FROM spy WHERE spy.date <= windows.started_on
                          ORDER BY spy.date DESC LIMIT 1) AS opening
      CROSS JOIN LATERAL (SELECT close FROM spy WHERE spy.date <= windows.settled_on
                          ORDER BY spy.date DESC LIMIT 1) AS closing
      WHERE arena_rounds.id = windows.id
    SQL
  end

  def down
    remove_column :arena_rounds, :benchmark_return_pct
  end
end
