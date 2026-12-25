# frozen_string_literal: true

# Assets::PriceType rounds. A decimal without a scale also spares the rewrite of a table of 1.6 GB.
class KeepMoreDecimalsOfSmallPrices < ActiveRecord::Migration[8.1]
  PRICES = {
    asset_values: %i[open high low close], assets: %i[current_price],
    arena_trades: %i[price], arena_positions: %i[entry_price exit_price]
  }.freeze
  PRECISIONS = { asset_values: 10, assets: 10, arena_trades: 14, arena_positions: 14 }.freeze

  def up = change_prices { {} }
  def down = change_prices { |table| { precision: PRECISIONS.fetch(table), scale: 4 } }

  private

  def change_prices
    PRICES.each do |table, columns|
      change_table(table, bulk: true) { |t| columns.each { |column| t.change column, :decimal, **yield(table) } }
    end
  end
end
