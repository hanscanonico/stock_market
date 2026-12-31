# frozen_string_literal: true

# The S&P 500 on weekdays from +from+, one close each, which the letters read through Letters::Fall.
module Sp500Closes
  def seed_sp500(from, *closes)
    asset = Asset.find_by(symbol: "^GSPC") || create(:index, symbol: "^GSPC", name: "S&P 500")
    dates = (from..).lazy.select(&:on_weekday?).first(closes.size)
    seed_asset_values(asset, dates) { |_date, i| { open: closes[i], close: closes[i] } }
    dates
  end
end

RSpec.configure do |config|
  config.include Sp500Closes
end
