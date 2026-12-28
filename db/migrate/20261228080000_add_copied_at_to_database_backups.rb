# frozen_string_literal: true

class AddCopiedAtToDatabaseBackups < ActiveRecord::Migration[8.1]
  def change
    add_column :database_backups, :copied_at, :datetime
  end
end
