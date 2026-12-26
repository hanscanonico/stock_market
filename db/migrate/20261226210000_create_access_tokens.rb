# frozen_string_literal: true

class CreateAccessTokens < ActiveRecord::Migration[8.1]
  def change
    create_table :access_tokens do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.string :digest, null: false, index: { unique: true }
      t.datetime :last_used_at

      t.timestamps
    end
  end
end
