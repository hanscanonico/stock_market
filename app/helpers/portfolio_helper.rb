# frozen_string_literal: true

module PortfolioHelper
  def holding_gain_loss_class(value)
    return "text-muted" if value.nil?

    value >= 0 ? "positive" : "negative"
  end

  def formatted_holding_gain_loss(value, currency = "USD")
    return "—" if value.nil?

    sign = value >= 0 ? "+" : ""
    "#{sign}#{format_asset_price(value, currency)}"
  end

  def formatted_holding_return_percent(value)
    return "—" if value.nil?

    sign = value >= 0 ? "+" : ""
    "#{sign}#{format('%.2f', value)}%"
  end

  def format_holding_price_or_dash(value, currency)
    return content_tag(:span, "—", class: "text-muted") if value.nil?

    format_asset_price(value, currency)
  end
end
