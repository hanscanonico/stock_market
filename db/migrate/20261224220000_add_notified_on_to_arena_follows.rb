# frozen_string_literal: true

class AddNotifiedOnToArenaFollows < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_follows, :notified_on, :date
  end
end
