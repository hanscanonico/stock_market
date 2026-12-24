# frozen_string_literal: true

module InvestmentSimulationHelper
  def simulation_value_class(value)
    value >= 0 ? "positive" : "negative"
  end

  def simulation_period(result)
    start_month, end_month = result.values_at(:start_date, :end_date).map { |date| l(date, format: "%B %Y") }
    t("investment_simulations.results.from_to", start: start_month, end: end_month)
  end

  def formatted_gain_loss(value, currency = "USD")
    sign = value >= 0 ? "+" : ""
    "#{sign}#{format_asset_price(value, currency)}"
  end

  def formatted_return_percent(value)
    # A loss that rounds to zero stays a negative zero, which prints with its minus sign.
    format("%+.2f%%", value.zero? ? 0 : value)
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

  def live_simulation_attributes(sim)
    return {} if sim.live_prices.symbols.empty?

    live_quotes_attributes("live_simulation", live_simulation_path(holdings: sim.holdings))
  end

  def simulation_limit_notice_class(limit_reached)
    limit_reached ? "simulation-limit-notice limit-reached" : "simulation-limit-notice"
  end
end
