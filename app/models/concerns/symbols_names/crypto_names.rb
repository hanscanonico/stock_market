# frozen_string_literal: true

module SymbolsNames
  module CryptoNames
    # Data lives in config/symbols/crypto.yml; loaded at boot.
    NAMES = SymbolsNames.load_names("crypto")
  end
end
