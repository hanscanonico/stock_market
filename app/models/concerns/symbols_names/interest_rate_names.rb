# frozen_string_literal: true

module SymbolsNames
  module InterestRateNames
    # Data lives in config/symbols/interest_rate.yml; loaded at boot.
    NAMES = SymbolsNames.load_names("interest_rate")
  end
end
