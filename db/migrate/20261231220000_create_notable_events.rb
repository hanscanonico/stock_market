# frozen_string_literal: true

class CreateNotableEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :notable_events do |t|
      t.string :kind, null: false
      t.string :subject, null: false
      t.string :variant, null: false
      t.date :occurred_on, null: false
      t.jsonb :facts, null: false, default: {}
      t.date :emailed_on
      t.timestamps
    end
    add_index :notable_events, %i[kind subject variant occurred_on], unique: true
    add_index :notable_events, :emailed_on
  end
end
