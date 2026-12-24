# frozen_string_literal: true

module AssetComparisonHelper
  def comparison_card_change(value) = tag.span(signed_change(value), class: change_direction(value))

  def comparison_period_text(period)
    t("assets.show.comparison.period", from: l(period[:from], format: :session), to: l(period[:to], format: :session))
  end

  def comparison_winner_text(stock, comparison_stock, performance_difference)
    winner, loser = performance_difference.positive? ? [stock, comparison_stock] : [comparison_stock, stock]

    t("assets.show.comparison.winner", winner: winner.processed_name, loser: loser.processed_name,
                                       points: format("%.2f", performance_difference.abs))
  end

  def show_comparison_winner?(comparison_stats)
    comparison_stats[:difference].abs > 0.01
  end
end
