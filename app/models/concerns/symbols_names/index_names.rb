# frozen_string_literal: true

module SymbolsNames
  module IndexNames
    # Data lives in config/symbols/index.yml; loaded at boot.
    NAMES = SymbolsNames.load_names("index")
  end
end
