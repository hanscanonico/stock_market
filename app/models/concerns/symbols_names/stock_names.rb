# frozen_string_literal: true

module SymbolsNames
  module StockNames
    # Data lives in config/symbols/stock.yml; loaded at boot.
    NAMES = SymbolsNames.load_names("stock")
  end
end
