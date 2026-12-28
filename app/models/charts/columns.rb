# frozen_string_literal: true

module Charts
  # Values side by side, each a column up or down from zero, with a second value marked across it. Places and sizes are
  # in % of the box.
  class Columns
    SIZE = 100.0
    MOST_STEPS = 5
    # A chart without any change has a scale too.
    LEAST_RANGE = 0.01
    # Of the room of a column: the rest separates it from the next one.
    COLUMN_SHARE = 0.7
    MARK_SHARE = 0.9
    WIDEST_ROOM = 10.0

    Column = Data.define(:value, :mark, :middle, :left, :top, :height)

    attr_reader :values

    # What each column stands for => [value, second value], nil where there is none.
    def initialize(values)
      @values = values
    end

    def columns
      @columns ||= values.each_value.with_index.map do |(value, mark), index|
        middle = (index + 0.5) * room
        bottom, top = [value.to_f, 0].minmax.map { |edge| scale.height_of(edge) }
        Column.new(value: value, mark: mark, middle: middle.round(2), left: (middle - (column_width / 2)).round(2),
                   top: top, height: (bottom - top).round(1))
      end
    end

    def column_width = width(COLUMN_SHARE)

    # One SVG path.
    def marks
      size = width(MARK_SHARE)
      columns.select(&:mark).map { "M#{(it.middle - (size / 2)).round(2)},#{scale.height_of(it.mark)}h#{size}" }.join
    end

    def levels = scale.round_values(step).map { |value| Level.new(value: value, height: scale.height_of(value)) }

    # The decimals that tell the levels apart.
    def precision = [-Math.log10(step).floor, 0].max

    private

    def width(share) = ([room, WIDEST_ROOM].min * share).round(2)
    def room = SIZE / values.size
    def step = @step ||= scale.round_step(MOST_STEPS)

    def scale = @scale ||= Scale.new([0, *values.values.flatten.compact].map(&:to_f), least: LEAST_RANGE, height: SIZE)
  end
end
