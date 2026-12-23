# frozen_string_literal: true

# The day of the close each open holding was bought at: the newest one stored by then. See docs/adr/0024.
class AddEntryPricedOnToArenaPositions < ActiveRecord::Migration[8.1]
  def up
    add_column :arena_positions, :entry_priced_on, :date
    execute <<~SQL.squish
      UPDATE arena_positions held SET entry_priced_on = (
        SELECT MAX(bar.date) FROM asset_values bar
        WHERE bar.asset_id = held.asset_id AND bar.date <= held.entry_date AND bar.created_at < held.created_at
      )
      FROM arena_rounds played
      WHERE played.id = held.arena_round_id AND played.status = 'open' AND held.status = 'open'
    SQL
  end

  def down
    remove_column :arena_positions, :entry_priced_on
  end
end
