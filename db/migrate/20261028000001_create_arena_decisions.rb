# frozen_string_literal: true

class CreateArenaDecisions < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_decisions do |t|
      t.references :arena_agent, null: false, foreign_key: true, index: false
      t.date :as_of, null: false
      t.string :model, null: false
      t.string :status, null: false
      t.jsonb :picks, null: false, default: []
      t.text :rationale
      t.jsonb :dropped_symbols, null: false, default: []
      t.jsonb :input_payload, null: false, default: {}
      t.integer :input_tokens
      t.integer :output_tokens
      t.text :error_message
      t.timestamps
    end

    add_index :arena_decisions, %i[arena_agent_id as_of], unique: true
  end
end
