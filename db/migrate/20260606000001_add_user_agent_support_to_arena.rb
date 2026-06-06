# frozen_string_literal: true

class AddUserAgentSupportToArena < ActiveRecord::Migration[8.0]
  def up
    add_column :arena_agents, :public, :boolean, null: false, default: false
    add_index :arena_agents, %i[public horizon]

    # Every agent that exists today is a house agent and belongs on the leaderboard.
    execute("UPDATE arena_agents SET public = TRUE")

    # Continuous (private sandbox) rounds have no settlement date.
    change_column_null :arena_rounds, :ends_on, true
  end

  def down
    change_column_null :arena_rounds, :ends_on, false
    remove_index :arena_agents, %i[public horizon]
    remove_column :arena_agents, :public
  end
end
