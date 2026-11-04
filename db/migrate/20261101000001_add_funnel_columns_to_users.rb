# frozen_string_literal: true

class AddFunnelColumnsToUsers < ActiveRecord::Migration[8.1]
  def up
    change_table :users, bulk: true do |t|
      t.datetime :analytics_consented_at
      t.datetime :activated_at
    end

    # Without this, an existing user's next watchlist item would report a first activation that happened long ago.
    execute <<~SQL.squish
      UPDATE users SET activated_at = LEAST(
        (SELECT MIN(created_at) FROM watchlist_items WHERE user_id = users.id),
        (SELECT MIN(created_at) FROM indicator_alerts WHERE user_id = users.id),
        (SELECT MIN(created_at) FROM saved_screeners WHERE user_id = users.id)
      )
    SQL
  end

  def down
    change_table :users, bulk: true do |t|
      t.remove :activated_at, :analytics_consented_at
    end
  end
end
