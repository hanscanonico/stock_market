# frozen_string_literal: true

# Keep in step with config/symbols/misfiled_bars.yml.
class DeleteTheMisfiledEqqqBar < ActiveRecord::Migration[8.1]
  def up
    asset_id = select_value("SELECT id FROM assets WHERE symbol = 'EQQQ.L'")
    return if asset_id.nil?

    execute("DELETE FROM asset_values WHERE asset_id = #{asset_id} AND date = '2026-12-18'")
    execute(<<~SQL.squish)
      UPDATE assets
      SET asset_values_count = (SELECT COUNT(*) FROM asset_values WHERE asset_id = #{asset_id}),
          current_price = latest.close, current_price_date = latest.date,
          daily_change_percent = ROUND((latest.close - latest.prior) / NULLIF(latest.prior, 0) * 100, 2)
      FROM (SELECT close, date, LAG(close) OVER (ORDER BY date) AS prior FROM asset_values
            WHERE asset_id = #{asset_id} ORDER BY date DESC LIMIT 1) latest
      WHERE id = #{asset_id}
    SQL
  end

  # The bar is still at the source: remove it from misfiled_bars.yml and run bin/rails data:refresh_history.
  def down; end
end
