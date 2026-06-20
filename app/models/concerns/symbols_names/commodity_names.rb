# frozen_string_literal: true

module SymbolsNames
  module CommodityNames
    # Data lives in config/symbols/commodity.yml; loaded at boot.
    NAMES = SymbolsNames.load_names("commodity")
  end
end
