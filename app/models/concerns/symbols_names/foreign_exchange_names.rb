# frozen_string_literal: true

module SymbolsNames
  module ForeignExchangeNames
    # Data lives in config/symbols/foreign_exchange.yml; loaded at boot.
    NAMES = SymbolsNames.load_names("foreign_exchange")
  end
end
