# frozen_string_literal: true

module Charts
  # Whole numbers side by side, each a column up from zero, and a second one down from it.
  class Counts < Ranges
    private

    # From [count, second count], or [count] alone.
    def rows = @rows ||= values.values.map { |up, down| [-down.to_i, up] }
    def step = [super, 1].max
  end
end
