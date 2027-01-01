# frozen_string_literal: true

module Charts
  # What one line became in percent of another over the years, 100 where they stand level, with a mark on one day.
  # Places are in % of the box.
  class Lead
    SIZE = 100.0
    LEVEL = 100
    MOST_STEPS = 4
    MOST_READINGS = 120

    Point = Data.define(:date, :value, :across, :down)

    attr_reader :marked_on

    delegate :years, to: :axis

    # [[date, percent of the other line]], the oldest first.
    def initialize(rows, marked_on: nil)
      @rows = rows
      @marked_on = marked_on
    end

    def points
      @points ||= @rows.map do |date, value|
        Point.new(date: date, value: value, across: axis.across(date), down: scale.height_of(value))
      end
    end

    def line = "M#{points.map { "#{it.across},#{it.down}" }.join(' ')}"
    def mark_across = marked_on && axis.across(marked_on)

    # One point every few months, the marked day and the latest, since a pointer or an arrow key can't stop at each.
    def readings
      step = (points.size / MOST_READINGS.to_f).ceil
      kept = points.each_slice(step).map(&:first) | [marked_point, points.last].compact
      kept.sort_by(&:date)
    end

    def marked_point = marked_on && points.find { it.date == marked_on }

    def levels
      (scale.round_values(scale.round_step(MOST_STEPS)) | [LEVEL]).sort.map do |value|
        Level.new(value: value, height: scale.height_of(value), marked: value == LEVEL)
      end
    end

    private

    def axis = @axis ||= TimeAxis.new(@rows.first.first, @rows.last.first)
    def scale = @scale ||= Scale.new([LEVEL, *@rows.map(&:last)].map(&:to_f), least: 20, height: SIZE)
  end
end
