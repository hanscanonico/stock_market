# frozen_string_literal: true

class CreateArenaAgents < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_agents do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.string :strategy_key, null: false
      t.string :horizon, null: false
      t.jsonb :config, null: false, default: {}
      t.references :user, foreign_key: true # nullable — reserved for future user-created agents
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    add_index :arena_agents, :slug, unique: true
    add_index :arena_agents, %i[horizon active]
  end
end
