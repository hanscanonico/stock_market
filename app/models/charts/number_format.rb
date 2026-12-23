# frozen_string_literal: true

module Charts
  # Intl.NumberFormat options for Chart.js. chart_js_loader.js picks them for a range of decimals and a money axis.
  module NumberFormat
    PERCENT = { style: "unit", unit: "percent" }.freeze
    PLAIN = {}.freeze

    def self.money(currency, decimals: 2..2)
      { style: "currency", currency: currency,
        minimumFractionDigits: decimals.min, maximumFractionDigits: decimals.max }
    end
  end
end
