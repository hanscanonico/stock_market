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

  def comparison_period_text(period)
    t("assets.show.comparison.period", from: l(period[:from], format: :session), to: l(period[:to], format: :session))
  end

  def comparison_winner_text(stock, comparison_stock, performance_difference)
    return nil if performance_difference.abs <= 0.01

    winner, loser = performance_difference.positive? ? [stock, comparison_stock] : [comparison_stock, stock]

    t("assets.show.comparison.winner", winner: winner.processed_name, loser: loser.processed_name,
                                       points: format("%.2f", performance_difference.abs))
  end

  def show_comparison_winner?(comparison_stats)
    return false unless comparison_stats

    comparison_stats[:difference][:performance].abs > 0.01
  end
end
