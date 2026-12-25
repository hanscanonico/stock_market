# frozen_string_literal: true

module Charts
  # Where values stand in a box, in +height+ units from its top. The box never covers less than +least+, so that a calm
  # line looks calm.
  class Scale
    def initialize(values, least:, height:)
      low, high = values.minmax
      room = [(least - (high - low)) / 2.0, 0].max
      @range = (low - room)..(high + room)
      @height = height
    end

    def height_of(value)
      return @height / 2 if @range.begin == @range.end

      ((@range.end - value) * @height / (@range.end - @range.begin)).round(1)
    end
  end
end
