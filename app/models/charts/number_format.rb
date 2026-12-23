# frozen_string_literal: true

module Charts
  # Intl.NumberFormat options for Chart.js. The axis of an amount of money sets its own decimals (chart_js_loader.js).
  module NumberFormat
    PERCENT = { style: "unit", unit: "percent" }.freeze
    PLAIN = {}.freeze

    def self.money(currency, decimals: 2..2)
      { style: "currency", currency: currency,
        minimumFractionDigits: decimals.min, maximumFractionDigits: decimals.max }
    end
  end
end
