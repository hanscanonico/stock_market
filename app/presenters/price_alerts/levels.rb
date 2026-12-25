# frozen_string_literal: true

module PriceAlerts
  # Prices worth waiting for on either side of an asset's newest one, from the highest to the lowest.
  class Levels
    Level = Data.define(:kind, :step, :price)
    # In percent of the price, except for rates: in points.
    STEPS = Hash.new([5, 10].freeze).merge("foreign_exchange" => [1, 2], "interest_rate" => [0.25, 0.5]).freeze

    # +decimals+ are those the price is shown with, so that a level is the price that its link names.
    def initialize(live, decimals:)
      @live = live
      @decimals = decimals
    end

    def all
      return [] unless @live.price&.positive?

      [*closes, *steps].map { |level| level.with(price: level.price.to_f.round(@decimals)) }
                       .select { |level| level.price.positive? && level.price != price }
                       .uniq(&:price).sort_by { |level| -level.price }
    end

    private

    def price = @price ||= @live.price.to_f.round(@decimals)

    # A high or a low that the price has passed is no longer ahead.
    def closes
      year = @live.key_figures.year_range
      return [] unless year

      record = Assets::RecordCloseService.call(asset: @live.asset)
      highs = { record: record&.close, year_high: year.high }.compact.select { |_, close| close > price }
      lows = { year_low: year.low }.select { |_, close| close < price }
      highs.merge(lows).map { |kind, close| Level.new(kind: kind, step: nil, price: close) }
    end

    def steps
      STEPS[@live.asset.category].flat_map { |step| [step, -step] }
                                 .map { |step| Level.new(kind: :step, step: step, price: moved(step)) }
    end

    def moved(step) = @live.asset.rate? ? price + step : price * (100 + step) / 100
  end
end
