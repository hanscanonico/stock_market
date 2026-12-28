# frozen_string_literal: true

module Charts
  # Values side by side, each a column up or down from zero, with a second value marked across it.
  class Columns < Ranges
    private

    # From [value, second value].
    def rows = @rows ||= values.values.map { |value, mark| [*[value.to_f, 0].minmax, mark] }
  end
end
