# frozen_string_literal: true

module PriceAlerts
  # Prices worth waiting for on either side of an asset's newest one, from the highest to the lowest.
  class Levels
    Level = Data.define(:kind, :step, :price)
    # In percent of the price, except for rates: in points.
    STEPS = Hash.new([5, 10].freeze).merge("foreign_exchange" => [1, 2], "interest_rate" => [0.25, 0.5]).freeze
    # Traded for decades before the first close we have, so the highest one may not be the record.
    LATE_HISTORY = %w[foreign_exchange commodity].freeze

    # +decimals+ are those the price is shown with, so that a level is the price that its link names.
    def self.build(live, decimals:) = new(live, decimals: decimals).all

    def initialize(live, decimals:)
      @asset = live.asset
      @price = live.price.to_f
      @year = live.key_figures.year_range
      @decimals = decimals
    end

    def all
      return [] unless @price.positive?

      [*closes, *steps].map { |level| level.with(price: shown(level.price)) }
                       .select { |level| level.price.positive? && level.price != shown(@price) }
                       .uniq(&:price).sort_by { |level| -level.price }
    end

    private

    def shown(price) = price.to_f.round(@decimals)

    # A high or a low that the price has passed is no longer ahead.
    def closes
      return [] unless @year

      highs = { record: record, year_high: @year.high }.compact.select { |_, close| close > @price }
      lows = { year_low: @year.low }.select { |_, close| close < @price }
      highs.merge(lows).map { |kind, close| Level.new(kind: kind, step: nil, price: close) }
    end

    def record
      Assets::RecordCloseService.call(asset: @asset)&.close unless LATE_HISTORY.include?(@asset.category)
    end

    def steps
      STEPS[@asset.category].flat_map { |step| [step, -step] }
                            .map { |step| Level.new(kind: :step, step: step, price: moved(step)) }
                            .select { |level| true_to_its_step?(level.price) }
    end

    def moved(step) = @asset.rate? ? @price + step : @price * (100 + step) / 100

    # The last decimal of a coin under a cent can be worth more than the step.
    def true_to_its_step?(price) = (shown(price) - price).abs <= (price - @price).abs / 10
  end
end
