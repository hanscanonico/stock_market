# frozen_string_literal: true

module SymbolsNames
  module InterestRateNames
    NAMES = {
      "^FVX" => { name: "US 5 Year Treasury", currency: "USD" },
      "^IRX" => { name: "US 3 Month Treasury", currency: "USD" },
      "^TNX" => { name: "US 10 Year Treasury", currency: "USD" },
      "^TYX" => { name: "US 30 Year Treasury", currency: "USD" }
    }.freeze
  end
end
