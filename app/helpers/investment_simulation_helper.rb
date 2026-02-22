# frozen_string_literal: true

module InvestmentSimulationHelper
  def simulation_value_class(value)
    value >= 0 ? "positive" : "negative"
  end

  def formatted_gain_loss(value, currency = "USD")
    sign = value >= 0 ? "+" : ""
    "#{sign}#{format_asset_price(value, currency)}"
  end

  def formatted_return_percent(value)
    sign = value >= 0 ? "+" : ""
    "#{sign}#{format('%.2f', value)}%"
  end

  def return_difference(main_result, comparison_result)
    main_result[:gain_loss_percent] - comparison_result[:gain_loss_percent]
  end

  def value_difference(main_result, comparison_result)
    main_result[:final_value] - comparison_result[:final_value]
  end

  def formatted_return_difference(main_result, comparison_result)
    diff = return_difference(main_result, comparison_result)
    formatted_return_percent(diff)
  end

  def formatted_value_difference(main_result, comparison_result, currency = "USD")
    diff = value_difference(main_result, comparison_result)
    formatted_gain_loss(diff, currency)
  end

  def return_difference_class(main_result, comparison_result)
    simulation_value_class(return_difference(main_result, comparison_result))
  end

  def value_difference_class(main_result, comparison_result)
    simulation_value_class(value_difference(main_result, comparison_result))
  end

  def simulation_limit_notice_class(limit_reached)
    limit_reached ? "simulation-limit-notice limit-reached" : "simulation-limit-notice"
  end
end
