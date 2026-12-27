# frozen_string_literal: true

class CreateDatabaseBackups < ActiveRecord::Migration[8.1]
  def change
    create_table :database_backups do |t|
      t.string :name, null: false
      t.datetime :created_at, null: false
    end
  end
end
