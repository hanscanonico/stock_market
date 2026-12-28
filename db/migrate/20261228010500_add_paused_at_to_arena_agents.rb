# frozen_string_literal: true

class AddPausedAtToArenaAgents < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_agents, :paused_at, :datetime
  end
end
