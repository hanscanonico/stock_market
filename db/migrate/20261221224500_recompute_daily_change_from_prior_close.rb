# frozen_string_literal: true

# Same rule as Assets::Value#change_percent_since.
class RecomputeDailyChangeFromPriorClose < ActiveRecord::Migration[8.1]
  def up
    execute(<<~SQL.squish)
      UPDATE assets
      SET daily_change_percent = (
        SELECT ROUND((latest.close - prior.close) / NULLIF(prior.close, 0) * 100, 2)
        FROM (SELECT close, date FROM asset_values WHERE asset_id = assets.id ORDER BY date DESC LIMIT 1) latest
        CROSS JOIN LATERAL (
          SELECT close FROM asset_values WHERE asset_id = assets.id AND date < latest.date ORDER BY date DESC LIMIT 1
        ) prior
      )
    SQL
  end

  # The next sync would recompute the same values.
  def down; end
end
