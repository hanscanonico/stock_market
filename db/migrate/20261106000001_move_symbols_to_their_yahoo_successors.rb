# frozen_string_literal: true

# Keep in step with config/symbols/*.yml and config/symbols/successors.yml.
class MoveSymbolsToTheirYahooSuccessors < ActiveRecord::Migration[8.1]
  SAME_SERIES = {
    "BK" => "BNY", "IAC" => "PPLI", "BITF" => "KEEL", "EQR" => "VMRK",
    "FTM-USD" => "S32684-USD", "MATIC-USD" => "POL28321-USD"
  }.freeze
  # Their stored bars are another instrument or an old adjustment basis, so the next sync imports afresh.
  NEW_SERIES = {
    "MMC" => "MRSH", "GRT-USD" => "GRT6719-USD", "MT.PA" => "MT.AS",
    "CU" => "HG=F", "CT" => "CT=F", "MWRD.L" => "IWRD.L"
  }.freeze
  JUNK_COPIES = %w[FX ORG].freeze
  RECLASSIFIED = {
    "CC" => ["Assets::Stock", "The Chemours Company"],
    "GF" => ["Assets::Stock", "The New Germany Fund Inc."],
    "HE" => ["Assets::Stock", "Hawaiian Electric Industries Inc."],
    "HG" => ["Assets::Stock", "Hamilton Insurance Group Ltd."],
    "KC" => ["Assets::Stock", "Kingsoft Cloud Holdings Limited"],
    "LE" => ["Assets::Stock", "Lands' End Inc."],
    "NG" => ["Assets::Stock", "NovaGold Resources Inc."],
    "PL" => ["Assets::Stock", "Planet Labs PBC"],
    "SB" => ["Assets::Stock", "Safe Bulkers Inc."],
    "WTI" => ["Assets::Stock", "W&T Offshore Inc."],
    "RB" => ["Assets::Etf", "ProShares Russell 2000 Dynamic Daily Buffer ETF"]
  }.freeze
  # The commodity list synced CL and ZS too, renaming these stocks every night.
  RESTORED_NAMES = { "CL" => "Colgate-Palmolive Company", "ZS" => "Zscaler Inc." }.freeze
  TYPE_TABLES = { "Assets::Stock" => "stocks", "Assets::Etf" => "etfs", "Assets::Commodity" => "commodities" }.freeze
  USER_REFERENCES = %w[watchlist_items indicator_alerts user_chart_preferences arena_positions arena_trades].freeze

  def up
    SAME_SERIES.each { |old, new| rename(old, new) if renamable?(old, new) }
    NEW_SERIES.each do |old, new|
      next unless renamable?(old, new)

      rename(old, new)
      empty(new)
    end
    JUNK_COPIES.each { |symbol| delete_unreferenced(symbol) }
    RECLASSIFIED.each { |symbol, (type, name)| reclassify(symbol, type, name) }
    RESTORED_NAMES.each { |symbol, name| restore_name(symbol, name) }
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private

  def asset_row(symbol)
    select_rows("SELECT id, assetable_type, assetable_id FROM assets WHERE symbol = #{quote(symbol)}").first
  end

  def renamable?(old, new)
    asset_row(old).present? && asset_row(new).nil?
  end

  def rename(old, new)
    execute("UPDATE assets SET symbol = #{quote(new)}, updated_at = NOW() WHERE symbol = #{quote(old)}")
  end

  def empty(symbol)
    id, = asset_row(symbol)
    return unless id

    execute("DELETE FROM asset_values WHERE asset_id = #{id}")
    execute("DELETE FROM indicator_snapshots WHERE asset_id = #{id}")
    execute(<<~SQL.squish)
      UPDATE assets SET asset_values_count = 0, current_price = NULL, current_price_date = NULL,
                        daily_change_percent = NULL, last_synced_at = NULL, updated_at = NOW()
      WHERE id = #{id}
    SQL
  end

  def delete_unreferenced(symbol)
    id, type, type_id = asset_row(symbol)
    return if id.nil? || USER_REFERENCES.any? { |table| select_value("SELECT 1 FROM #{table} WHERE asset_id = #{id}") }

    %w[asset_values asset_descriptions indicator_snapshots saved_screener_matches].each do |table|
      execute("DELETE FROM #{table} WHERE asset_id = #{id}")
    end
    execute("UPDATE asset_sync_attempts SET asset_id = NULL WHERE asset_id = #{id}")
    execute("DELETE FROM assets WHERE id = #{id}")
    execute("DELETE FROM #{TYPE_TABLES.fetch(type)} WHERE id = #{type_id}")
  end

  def reclassify(symbol, type, name)
    id, old_type, old_type_id = asset_row(symbol)
    return unless old_type == "Assets::Commodity"

    type_id = select_value(
      "INSERT INTO #{TYPE_TABLES.fetch(type)} (created_at, updated_at) VALUES (NOW(), NOW()) RETURNING id"
    )
    execute(<<~SQL.squish)
      UPDATE assets SET assetable_type = #{quote(type)}, assetable_id = #{type_id}, name = #{quote(name)}, updated_at = NOW()
      WHERE id = #{id}
    SQL
    execute("DELETE FROM commodities WHERE id = #{old_type_id}")
    execute("DELETE FROM asset_descriptions WHERE asset_id = #{id}")
  end

  def restore_name(symbol, name)
    id, type, = asset_row(symbol)
    return unless type == "Assets::Stock"

    execute("UPDATE assets SET name = #{quote(name)}, updated_at = NOW() WHERE id = #{id}")
    execute("DELETE FROM asset_descriptions WHERE asset_id = #{id}")
  end
end
