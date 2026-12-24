# frozen_string_literal: true

module CurrentMarketsHelper
  def current_market_name(asset)
    t("markets.names").merge(t("current_markets.names")).fetch(asset.symbol.to_sym)
  end
end
