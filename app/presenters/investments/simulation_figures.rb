# frozen_string_literal: true

module Investments
  # What the page of a simulation and its updates show alike.
  module SimulationFigures
    def compared? = result[:comparison].present?
    def two_currencies? = compared? && asset.currency_or_usd != comparison_asset.currency_or_usd

    # Nil on the day of a split: the shares keep their last close, whose scale is not that of the current price.
    def final_live_price
      live = live_prices.price_of(asset)
      live if live&.price == result[:final_price]
    end
  end
end
