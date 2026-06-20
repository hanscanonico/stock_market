# frozen_string_literal: true

module SymbolsNames
  module EtfNames
    # Data lives in config/symbols/etf.yml; loaded at boot.
    NAMES = SymbolsNames.load_names("etf")
  end
end
