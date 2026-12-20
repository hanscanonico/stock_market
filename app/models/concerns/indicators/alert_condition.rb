# frozen_string_literal: true

module Indicators
  module AlertCondition
    # Crossing comparators need the previous values of both series; level
    # comparators (is_above/is_below) only the current ones.
    def crosses?
      Comparator.fetch(comparator).crossing?
    end

    def indicator_specs
      [IndicatorSpec.left(self), IndicatorSpec.compare(self)].compact
    end

    def condition_met?(curr_left:, curr_right:, prev_left: nil, prev_right: nil)
      Comparator.fetch(comparator).met?(curr_left: curr_left, curr_right: curr_right,
                                        prev_left: prev_left, prev_right: prev_right)
    end
  end
end
