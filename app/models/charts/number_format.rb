# frozen_string_literal: true

module Charts
  # Intl.NumberFormat options for Chart.js. chart_figures.js picks them for a range of decimals and a money axis.
  module NumberFormat
    PERCENT = { style: "unit", unit: "percent" }.freeze
    CHANGE = PERCENT.merge(signDisplay: "exceptZero").freeze
    PLAIN = {}.freeze

    # chart_figures.js writes +symbol+, the unit of the prices on the page, where a French browser would write "$US".
    def self.money(currency, decimals: 2..2)
      { style: "currency", currency: currency, symbol: ApplicationHelper::CURRENCY_UNITS.fetch(currency, currency),
        minimumFractionDigits: decimals.min, maximumFractionDigits: decimals.max }
    end
  end
end
