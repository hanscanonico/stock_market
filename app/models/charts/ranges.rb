# frozen_string_literal: true

module Charts
  # Columns side by side, each from a low to a high value, with another one marked across it. Places and sizes are in %
  # of the box.
  class Ranges
    SIZE = 100.0
    MOST_STEPS = 5
    # A chart without any change has a scale too.
    LEAST_RANGE = 0.01
    # Of the room of a column: the rest separates it from the next one.
    COLUMN_SHARE = 0.7
    MARK_SHARE = 0.9
    WIDEST_ROOM = 10.0

    attr_reader :values

    def to_partial_path = "shared/columns"

    # What each column stands for => [low, high, value marked across], nil where there is no such value.
    def initialize(values, most_steps: MOST_STEPS, widest_room: WIDEST_ROOM)
      @values = values
      @most_steps = most_steps
      @widest_room = widest_room
    end

    def middles = @middles ||= rows.each_index.map { |index| ((index + 0.5) * room).round(2) }

    # What stands above zero, what stands below it, and the marks: one SVG path each.
    def above = area { |value| [value, 0].max }
    def below = area { |value| [value, 0].min }

    def marks
      size = width(MARK_SHARE)
      each_column.filter_map do |middle, (_, _, mark)|
        "#{start(middle, size)},#{scale.height_of(mark)}h#{size}" if mark
      end.join
    end

    def levels = scale.round_values(step).map { |value| Level.new(value: value, height: scale.height_of(value)) }

    # The decimals that tell the levels apart.
    def precision = [-Math.log10(step).floor, 0].max

    private

    # [[low, high, value marked across]]
    def rows = values.values

    def area(&)
      size = width(COLUMN_SHARE)
      each_column.filter_map do |middle, (low, high, _)|
        bottom, top = [low, high].map(&).map { |value| scale.height_of(value) }
        "#{start(middle, size)},#{top}h#{size}V#{bottom}h-#{size}z" if bottom > top
      end.join
    end

    def each_column = middles.zip(rows)
    def start(middle, size) = "M#{(middle - (size / 2)).round(2)}"
    def width(share) = ([room, @widest_room].min * share).round(2)
    def room = SIZE / rows.size
    def step = @step ||= scale.round_step(@most_steps)
    def scale = @scale ||= Scale.new([0, *rows.flatten.compact].map(&:to_f), least: LEAST_RANGE, height: SIZE)
  end
end
