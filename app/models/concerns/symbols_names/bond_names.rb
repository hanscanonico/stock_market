# frozen_string_literal: true

module SymbolsNames
  module BondNames
    # Data lives in config/symbols/bond.yml; loaded at boot.
    NAMES = SymbolsNames.load_names("bond")
  end
end
