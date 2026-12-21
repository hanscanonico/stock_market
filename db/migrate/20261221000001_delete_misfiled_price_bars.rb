# frozen_string_literal: true

# Keep in step with config/symbols/misfiled_bars.yml.
class DeleteMisfiledPriceBars < ActiveRecord::Migration[8.1]
  DAYS = {
    "COMP5692-USD" => ["-infinity", "2019-06-22"],
    "OP-USD" => ["-infinity", "2022-10-05"],
    "SUI20947-USD" => ["-infinity", "2023-05-02"],
    "TIA-USD" => ["-infinity", "2025-03-08"],
    "AAVE-USD" => ["-infinity", "2020-10-02"],
    "NVR" => ["-infinity", "1993-09-30"],
    "ATO.PA" => %w[2024-11-12 2024-12-05]
  }.freeze

  def up
    DAYS.each do |symbol, (from, through)|
      asset_id = select_value("SELECT id FROM assets WHERE symbol = #{quote(symbol)}")
      next if asset_id.nil?

      execute(<<~SQL.squish)
        DELETE FROM asset_values WHERE asset_id = #{asset_id} AND date BETWEEN #{quote(from)} AND #{quote(through)}
      SQL
      execute(<<~SQL.squish)
        UPDATE assets SET asset_values_count = (SELECT COUNT(*) FROM asset_values WHERE asset_id = #{asset_id})
        WHERE id = #{asset_id}
      SQL
    end
  end

  # The bars are still at the source: remove them from misfiled_bars.yml and run bin/rails data:refresh_history.
  def down; end
end
