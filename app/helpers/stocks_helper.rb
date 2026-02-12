# frozen_string_literal: true

module StocksHelper
  def category_display_name(category)
    case category
    when "stock"
      "Stocks"
    when "index"
      "Indices"
    when "crypto"
      "Crypto"
    when "foreign_exchange"
      "Forex"
    when "commodity"
      "Commodities"
    when "interest_rate"
      "Rates"
    when "bond"
      "Bonds"
    else
      category.to_s.titleize
    end
  end
end
