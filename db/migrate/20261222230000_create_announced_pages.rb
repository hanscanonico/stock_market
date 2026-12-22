# frozen_string_literal: true

class CreateAnnouncedPages < ActiveRecord::Migration[8.1]
  def change
    create_table :announced_pages do |t|
      t.string :url, null: false, index: { unique: true }
      t.date :changed_on
      t.timestamps
    end
  end
end
