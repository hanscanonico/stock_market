# frozen_string_literal: true

class AddIdempotencyIndexToArenaTrades < ActiveRecord::Migration[8.1]
  def change
    # A round trades a given asset at most once per side per day (one rebalance
    # per round per day). This unique index makes that invariant the database's
    # job: a retry or double-dispatch that tried to re-book the same logical trade
    # fails loudly instead of silently doubling a position or a cash movement.
    add_index :arena_trades, %i[arena_round_id asset_id side executed_on],
              unique: true, name: "index_arena_trades_idempotency"
  end
end
