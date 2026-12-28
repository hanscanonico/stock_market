# frozen_string_literal: true

module Charts
  # Bars that leave one zero line, losses to its left and gains to its right. Places and sizes are in % of the room.
  class Bars
    ROOM = 100.0
    # The bars of a quiet month look quiet.
    LEAST_RANGE = 10

    def initialize(values)
      @scale = Scale.new([0, *values], least: LEAST_RANGE, height: ROOM)
    end

    def zero = place(0)
    def start_of(value) = [place(value), zero].min
    def size_of(value) = (place(value) - zero).abs.round(1)

    private

    # The scale counts down from its highest value.
    def place(value) = (ROOM - @scale.height_of(value)).round(1)
  end
end
