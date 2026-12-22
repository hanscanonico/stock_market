# frozen_string_literal: true

# Only the old ranking read it; index_arena_rounds_on_horizon_and_status_and_ends_on serves the new one.
class DropArenaRoundsStartedOnIndex < ActiveRecord::Migration[8.1]
  def change
    remove_index :arena_rounds, %i[horizon started_on return_pct],
                 name: "index_arena_rounds_on_horizon_and_started_on_and_return_pct"
  end
end
