# frozen_string_literal: true

class AddWatchlistMoveEmails < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :watchlist_move_percent, :integer
    add_column :watchlist_items, :moved_on, :date
  end
end
