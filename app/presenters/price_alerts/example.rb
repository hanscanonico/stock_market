# frozen_string_literal: true

module PriceAlerts
  # An alert on an asset, set three months ago: for each round price, the day its email would have left.
  class Example
    SESSIONS = 64
    # About how many prices the slider has, and what the gap between two of them starts with.
    LEVELS = 25
    ROUND = [1, 2, 5, 10].freeze
    # How far across the chart the email of the first price shown leaves, as near as can be.
    FIRST_SHOWN = 65

    Bar = Data.define(:date, :low, :high, :close)
    # +down+ and +across+ in percent of the chart. Without a day, the price hasn't been reached.
    Level = Data.define(:price, :down, :across, :date)

    attr_reader :asset

    def self.build = Asset.find_by(id: KnownShareService.call)&.then { |share| on(share) }

    # Nil for an asset without three months of prices, or so calm that it reached no round one.
    def self.on(asset)
      bars = QuotedBarsService.call(asset: asset, sessions: SESSIONS)
      new(asset: asset, bars: bars).then { |example| example if example.shown } if bars.size == SESSIONS
    end

    def initialize(asset:, bars:)
      @asset = asset
      @bars = bars.map { |bar| Bar.new(*bar) }
    end

    def start = @bars.first
    def finish = @bars.last

    def step = plain(gap)

    def levels = @levels ||= prices.map { |price| level(price) }

    def shown = @shown ||= levels.select(&:date).min_by { |level| (level.across - FIRST_SHOWN).abs }

    def line = points(&:close).join(" ")

    # Around the closes, the prices of each day: an alert goes off at any of them.
    def range = [*points(&:high), *points(&:low).reverse].join(" ")

    private

    # Fractions: 4.1 / 0.05 is just under 82 with floats.
    def low = @low ||= @bars.map(&:low).min.to_r
    def high = @high ||= @bars.map(&:high).max.to_r

    # One beyond each end, that the asset hasn't reached.
    def prices
      @prices ||= ([(low / gap).ceil - 1, 1].max..((high / gap).floor + 1)).map { |count| plain(count * gap) }
    end

    # A fraction, whose multiples stay round where those of 0.1 don't. No finer than the prices shown.
    def gap
      @gap ||= begin
        ideal = [(high - low) / LEVELS, 10r**-ApplicationController.helpers.price_decimals(asset, finish.close)].max
        ROUND.map { |digit| digit * (10r**Math.log10(ideal).floor) }.min_by { |gap| (ideal - gap).abs }
      end
    end

    def plain(number) = number.denominator == 1 ? number.to_i : number.to_f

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
