# frozen_string_literal: true

# A sync writes the names of config/symbols/stock.yml too, but not before the next close.
class ShortenNamesOfEuropeanStocks < ActiveRecord::Migration[8.1]
  def up
    SymbolsNames::StockNames::NAMES.each do |symbol, names|
      Asset.find_by(symbol: symbol)&.update!(name: names[:name]) unless Asset.us_ticker?(symbol)
    end
  end

  def down; end
end
