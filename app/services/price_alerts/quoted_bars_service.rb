# frozen_string_literal: true

module PriceAlerts
  # The last days of an asset at the prices of the time: each dividend has lowered those stored for the days before it.
  class QuotedBarsService
    include Callable

    def initialize(asset:, sessions:)
      @asset = asset
      @sessions = sessions
    end

    def call
      scale = 1
      paid_next = 0
      latest_first.map do |date, low, high, close, dividend|
        scale *= 1 + (paid_next / (close * scale)) if paid_next.positive?
        paid_next = dividend || 0
        [date, *[low, high, close].map { |price| scale == 1 ? price : undone(price * scale) }]
      end.reverse
    end

    private

    # One digit less than is stored, whose rounding would leave 56.7999 for a price of 56.80.
    def undone(price) = price.round(Assets::PriceType.decimals(price) - 1)

    def latest_first
      @asset.asset_values.recent.limit(@sessions).pluck(:date, :low, :high, :close, :dividends)
    end
  end
end
