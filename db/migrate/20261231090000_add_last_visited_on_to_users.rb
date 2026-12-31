# frozen_string_literal: true

class AddLastVisitedOnToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :last_visited_on, :date
  end
end
