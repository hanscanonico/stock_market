# frozen_string_literal: true

module Charts
  # Intl.NumberFormat options for Chart.js. chart_figures.js picks them for a range of decimals and a money axis.
  module NumberFormat
    PERCENT = { style: "unit", unit: "percent" }.freeze
    PLAIN = {}.freeze

    # In French, the browser would write "$US", "£GB" and "JPY".
    SHORT_UNITS = %w[USD GBP JPY].freeze

    def self.money(currency, decimals: 2..2)
      { style: "currency", currency: currency, currencyDisplay: ("narrowSymbol" if SHORT_UNITS.include?(currency)),
        minimumFractionDigits: decimals.min, maximumFractionDigits: decimals.max }.compact
    end
  end
end
