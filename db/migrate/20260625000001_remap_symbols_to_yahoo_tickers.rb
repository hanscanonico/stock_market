# frozen_string_literal: true

# Renames assets whose generic tickers collided with the wrong instrument on
# Yahoo Finance (defunct namesake coins / non-resolving spot codes) to Yahoo's
# canonical tickers, matching the new keys in config/symbols/*.yml.
#
# Done in place (UPDATE symbol) rather than letting the daily sync create fresh
# rows: that preserves asset_id, so all AssetValue / WatchlistItem /
# IndicatorAlert / UserChartPreference / Arena::Position / Arena::Trade rows keep
# pointing at the same asset. Without this, the next scheduled sync would create
# new GC=F / APT21794-USD rows and orphan the old XAU-USD / APT-USD ones.
#
# Idempotent: skips a pair if the old row is gone or the new symbol already
# exists (re-runs, or environments already renamed by hand).
class RemapSymbolsToYahooTickers < ActiveRecord::Migration[8.1]
  REMAP = {
    "APT-USD" => "APT21794-USD",
    "ARB-USD" => "ARB11841-USD",
    "UNI-USD" => "UNI7083-USD",
    "SUI-USD" => "SUI20947-USD",
    "COMP-USD" => "COMP5692-USD",
    "XAU-USD" => "GC=F",
    "XAG-USD" => "SI=F",
    "XPT-USD" => "PL=F",
    "XPD-USD" => "PA=F"
  }.freeze

  def up
    REMAP.each { |old, new| rename_symbol(old, new) }
  end

  def down
    REMAP.each { |old, new| rename_symbol(new, old) }
  end

  private

  def rename_symbol(from, to)
    return unless symbol_exists?(from)
    return if symbol_exists?(to) # unique index would reject the rename; leave as-is

    execute(sanitize_sql(["UPDATE assets SET symbol = ? WHERE symbol = ?", to, from]))
  end

  def symbol_exists?(symbol)
    select_value(sanitize_sql(["SELECT 1 FROM assets WHERE symbol = ? LIMIT 1", symbol])).present?
  end

  def sanitize_sql(array)
    ActiveRecord::Base.send(:sanitize_sql_array, array)
  end
end
