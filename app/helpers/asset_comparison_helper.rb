# frozen_string_literal: true

module AssetComparisonHelper
  def comparison_value_class(value)
    value >= 0 ? "positive" : "negative"
  end

  def formatted_percent_change(value)
    format("%+.2f", value)
  end

  def formatted_price_difference(value, currency = "USD")
    "#{currency_unit(currency)}#{format('%+.2f', value)}"
  end

  def comparison_winner_text(stock, comparison_stock, performance_difference)
    return nil if performance_difference.abs <= 0.01

    diff_abs = format("%.2f", performance_difference.abs)

    if performance_difference.positive?
      "#{stock.name} outperformed #{comparison_stock.name} by #{diff_abs}%"
    else
      "#{comparison_stock.name} outperformed #{stock.name} by #{diff_abs}%"
    end
  end

  def show_comparison_winner?(comparison_stats)
    return false unless comparison_stats

    comparison_stats[:difference][:performance].abs > 0.01
  end
end
