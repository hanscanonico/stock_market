# frozen_string_literal: true

module Charts
  # How far below its high a price stood over the years, as an area under 0%. Places are in % of the box.
  class BelowHigh
    SIZE = 100.0
    MOST_STEPS = 5
    MOST_READINGS = 200

    Point = Data.define(:date, :fall, :across, :down)

    attr_reader :threshold

    delegate :years, to: :axis

    def to_partial_path = "shared/below_high"

    # [[date, % from the high]], the oldest first. +threshold+ is a fall drawn across the box.
    def initialize(falls, threshold:)
      @falls = falls
      @threshold = threshold
    end

    def points
      @points ||= @falls.map do |date, fall|
        Point.new(date: date, fall: fall, across: axis.across(date), down: scale.height_of(fall))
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

    # Enough for a small picture.
    def thinned = self.class.new(readings.map { [it.date, it.fall] }, threshold: threshold)

    def deepest = points.min_by(&:fall)

    def levels
      (scale.round_values(scale.round_step(MOST_STEPS)) | [@threshold]).map do |value|
        Level.new(value: value, height: scale.height_of(value), marked: value == @threshold)
      end
    end

    private

    def axis = @axis ||= TimeAxis.new(@falls.first.first, @falls.last.first)
    def scale = @scale ||= Scale.new([0, @threshold, *@falls.map(&:last)].map(&:to_f), least: 0, height: SIZE)
  end
end
