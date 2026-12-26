# frozen_string_literal: true

class CreateAssistantUsages < ActiveRecord::Migration[8.1]
  def change
    create_table :assistant_usages do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.date :used_on, null: false
      t.integer :calls, null: false, default: 0

      t.timestamps
      t.index %i[user_id used_on], unique: true
      t.index :used_on
    end
  end
end
