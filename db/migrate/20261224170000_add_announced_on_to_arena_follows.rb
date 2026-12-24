# frozen_string_literal: true

class AddAnnouncedOnToArenaFollows < ActiveRecord::Migration[8.1]
  def change
    add_column :arena_follows, :announced_on, :date
  end
end
