# frozen_string_literal: true

module Indicators
  module AlertCondition
    # Crossing comparators need the previous values of both series; level
    # comparators (is_above/is_below) only the current ones.
    def crosses?
      comparator.start_with?("crosses_")
    end

    def condition_met?(curr_left:, curr_right:, prev_left: nil, prev_right: nil)
      case comparator
      when "crosses_above"
        (prev_left - prev_right) <= 0 && (curr_left - curr_right).positive?
      when "crosses_below"
        (prev_left - prev_right) >= 0 && (curr_left - curr_right).negative?
      when "is_above"
        curr_left > curr_right
      when "is_below"
        curr_left < curr_right
      else
        false
      end
    end
  end
end
