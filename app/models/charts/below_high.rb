# frozen_string_literal: true

module Charts
  # How far below its high a price stood over the years, as an area under 0%. Places are in % of the box.
  class BelowHigh
    SIZE = 100.0
    MOST_STEPS = 5
    MOST_READINGS = 200
    MOST_YEARS = 7
    YEAR_STEPS = [1, 2, 5, 10, 20].freeze

    Point = Data.define(:date, :fall, :across, :down)

    attr_reader :threshold

    # [[date, % from the high]], the oldest first. +threshold+ is a fall drawn across the box.
    def initialize(falls, threshold:)
      @falls = falls
      @threshold = threshold
    end

    def points
      @points ||= @falls.map do |date, fall|
        Point.new(date: date, fall: fall, across: across(date), down: scale.height_of(fall))
      end
    end

    def edge = "M#{points.map { "#{it.across},#{it.down}" }.join(' ')}"
    def area = "#{edge}V0H0Z"

    # The deepest point of every few months, since a pointer or an arrow key can't stop at each of them. And the latest.
    def readings
      *earlier, latest = points
      step = (points.size / MOST_READINGS.to_f).ceil
      [*earlier.each_slice(step).map { |months| months.min_by(&:fall) }, latest]
    end

    def deepest = points.min_by(&:fall)

    def levels
      (scale.round_values(scale.round_step(MOST_STEPS)) | [@threshold]).map do |value|
        Level.new(value: value, height: scale.height_of(value), marked: value == @threshold)
      end
    end

    def years
      span = (dates.first.year + 1)..dates.last.year
      step = YEAR_STEPS.find { |years| span.count <= years * MOST_YEARS } || YEAR_STEPS.last
      span.select { |year| (year % step).zero? }.map { |year| [year, across(Date.new(year))] }
    end

    private

    def dates = @dates ||= @falls.map(&:first)
    def across(date) = ((date - dates.first) * SIZE / [dates.last - dates.first, 1].max).to_f.round(1)

    def scale = @scale ||= Scale.new([0, @threshold, *@falls.map(&:last)].map(&:to_f), least: 0, height: SIZE)
  end
end
