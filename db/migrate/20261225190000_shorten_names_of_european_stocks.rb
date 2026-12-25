# frozen_string_literal: true

# config/symbols/stock.yml names them without their legal form. Each sync writes the name too, at the next close.
class ShortenNamesOfEuropeanStocks < ActiveRecord::Migration[8.1]
  def up
    SymbolsNames::StockNames::NAMES.each do |symbol, names|
      Asset.find_by(symbol: symbol)&.update!(name: names[:name]) unless Asset.us_ticker?(symbol)
    end
  end

  def down; end
end
