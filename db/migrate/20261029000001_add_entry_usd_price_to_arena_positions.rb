# frozen_string_literal: true

class AddEntryUsdPriceToArenaPositions < ActiveRecord::Migration[8.1]
  def up
    add_column :arena_positions, :entry_usd_price, :decimal, precision: 20, scale: 10

    # Each position's buy trade shares its round, asset and entry date; only a unique match is used.
    execute <<~SQL.squish
      UPDATE arena_positions p
      SET entry_usd_price = ROUND((ABS(t.cash_delta) - t.fee) / p.shares, 10)
      FROM arena_trades t
      WHERE t.arena_round_id = p.arena_round_id
        AND t.asset_id = p.asset_id
        AND t.side = 'buy'
        AND t.executed_on = p.entry_date
        AND p.shares > 0
        AND (SELECT COUNT(*) FROM arena_trades d
             WHERE d.arena_round_id = p.arena_round_id AND d.asset_id = p.asset_id
               AND d.side = 'buy' AND d.executed_on = p.entry_date) = 1
    SQL

    unmatched = select_values("SELECT id FROM arena_positions WHERE entry_usd_price IS NULL ORDER BY id")
    say "arena_positions without a unique buy trade, left NULL: #{unmatched.join(', ')}" if unmatched.any?
  end

  def down
    remove_column :arena_positions, :entry_usd_price
  end
end
