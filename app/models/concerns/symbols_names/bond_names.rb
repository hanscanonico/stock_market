# frozen_string_literal: true

module SymbolsNames
  module BondNames
    NAMES = {
      "^FVX" => { name: "US 5 Year Treasury Bond", currency: "USD" },
      "^IRX" => { name: "US 3 Month Treasury Bond", currency: "USD" },
      "^TNX" => { name: "US 10 Year Treasury Bond", currency: "USD" },
      "^TYX" => { name: "US 30 Year Treasury Bond", currency: "USD" }
    }.freeze
  end
end
