# frozen_string_literal: true

module PriceAlerts
  # An alert on a share, set three months ago: for each round price, the day its email would have left.
  class Example
    # In dollars, between two prices of the slider, and about how many of them it has.
    STEPS = [0.5, 1, 2, 5, 10, 20, 50, 100].freeze
    LEVELS = 25
    # How far across the chart the email of the first price shown leaves, as near as can be.
    FIRST_SHOWN = 65

    Bar = Data.define(:date, :low, :high, :close)
    # +down+ and +across+ in percent of the chart. Without a day, the price hasn't been reached.
    Level = Data.define(:price, :down, :across, :date)

    attr_reader :asset

    # Nil too for a share so calm that no round price was reached.
    def self.build
      found = ExampleService.call
      asset = Asset.find_by(id: found.asset_id) if found
      new(asset: asset, bars: found.bars).then { |example| example if example.shown } if asset
    end

    def initialize(asset:, bars:)
      @asset = asset
      @bars = bars.map { |bar| Bar.new(*bar) }
    end

    def start = @bars.first
    def finish = @bars.last

    def step = @step ||= STEPS.min_by { |step| (((high - low) / LEVELS) - step).abs }

    def levels = @levels ||= prices.map { |price| level(price) }

    def shown = @shown ||= levels.select(&:date).min_by { |level| (level.across - FIRST_SHOWN).abs }

    def line = points(&:close).join(" ")

    # Around the closes, the prices of each day: an alert goes off at any of them.
    def range = [*points(&:high), *points(&:low).reverse].join(" ")

    private

    def low = @low ||= @bars.map(&:low).min.to_f
    def high = @high ||= @bars.map(&:high).max.to_f

    # One beyond each end, that the share hasn't reached.
    def prices
      @prices ||= ([(low / step).ceil - 1, 1].max..((high / step).floor + 1)).map { |count| count * step }
    end

    def level(price)
      index = day_reached(price)
      Level.new(price: price, down: down(price), across: index && across(index), date: index && @bars[index].date)
    end

    # As PriceAlert decides it, from the price of the day it is set on. That very price can't have an alert.
    def day_reached(price)
      return if price == start.close

      rise = price > start.close
      @bars.each_index.drop(1).find { |index| rise ? @bars[index].high >= price : @bars[index].low <= price }
    end

    def points = @bars.each_with_index.map { |bar, index| "#{across(index)},#{down(yield(bar))}" }
    def across(index) = (index * 100.0 / (@bars.size - 1)).round(1)
    def down(price) = scale.height_of(price.to_f)

    def scale = @scale ||= Charts::Scale.new(prices, least: 0, height: 100)
  end
end
