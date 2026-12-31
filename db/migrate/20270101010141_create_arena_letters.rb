# frozen_string_literal: true

class CreateArenaLetters < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_letters do |t|
      t.references :arena_round, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :model, null: false
      t.string :status, null: false
      t.jsonb :facts, null: false, default: {}
      t.text :reasons_en
      t.text :reasons_fr
      t.text :mistakes_en
      t.text :mistakes_fr
      t.integer :requests, null: false, default: 0
      t.integer :input_tokens, null: false, default: 0
      t.integer :output_tokens, null: false, default: 0
      t.text :error_message
      t.timestamps
    end
    add_check_constraint :arena_letters, "status IN ('writing', 'waiting', 'published', 'failed')",
                         name: "arena_letters_status"
    add_check_constraint :arena_letters, "status <> 'published' OR (reasons_en IS NOT NULL AND reasons_fr IS NOT NULL " \
                                         "AND mistakes_en IS NOT NULL AND mistakes_fr IS NOT NULL)",
                         name: "arena_letters_published_words"
  end
end
