# frozen_string_literal: true

module Charts
  # Intl.NumberFormat options: Chart.js writes both its axis and its tooltip with them.
  module NumberFormat
    PERCENT = { style: "unit", unit: "percent" }.freeze
    PLAIN = {}.freeze

    # "$338.14", but "$350" for a whole amount.
    def self.money(currency, decimals: 2..2)
      { style: "currency", currency: currency, minimumFractionDigits: decimals.min, maximumFractionDigits: decimals.max,
        trailingZeroDisplay: "stripIfInteger" }
    end
  end
end
