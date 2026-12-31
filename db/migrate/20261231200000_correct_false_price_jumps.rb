# frozen_string_literal: true

# Applies config/symbols/misfiled_bars.yml and rescaled_bars.yml to the bars already stored for these symbols.
class CorrectFalsePriceJumps < ActiveRecord::Migration[8.1]
  SYMBOLS = %w[AVB DHR VTR VIV.PA ETN ABT RIG TMUS ASML.AS AC.PA EQQQ.L].freeze
  FIELDS = %i[date open high low close volume].freeze

  def up
    SYMBOLS.each do |symbol|
      asset = Asset.find_by(symbol: symbol)
      next if asset.nil?

      drop_misfiled(asset)
      rescale(asset)
      asset.refresh_price_cache!
      Asset.reset_counters(asset.id, :asset_values)
    end
  end

  # The bars are still at the source: remove the rows from both files and run bin/rails data:refresh_history.
  def down; end

  private

  def drop_misfiled(asset)
    dates = asset.asset_values.pluck(:date).select { |date| SymbolsNames::MisfiledBars.include?(asset.symbol, date) }
    asset.asset_values.where(date: dates).delete_all
  end

  def rescale(asset)
    rows = asset.asset_values.order(:date).pluck(*FIELDS).map { |values| FIELDS.zip(values).to_h }
    rescaled = BarRescale.apply(asset.symbol, rows) - rows
    return if rescaled.empty?

    Assets::Value.upsert_all(rescaled.map { |row| row.merge(asset_id: asset.id) }, unique_by: %i[asset_id date],
                                                                                   update_only: FIELDS - [:date])
  end
end
