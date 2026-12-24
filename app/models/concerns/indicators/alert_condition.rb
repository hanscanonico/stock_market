# frozen_string_literal: true

module Indicators
  module AlertCondition
    # Crossing comparators need the previous values of both series; level
    # comparators (is_above/is_below) only the current ones.
    def crosses?
      Comparator.fetch(comparator).crossing?
    end

    # :holds, :does_not_hold or :cant_tell, from each side's [previous, current] values.
    def state_for(left, right)
      needed = crosses? ? 2 : 1
      return :cant_tell if [left, right].any? { |pair| pair.nil? || pair.last(needed).any?(&:nil?) }

      met = condition_met?(curr_left: left[1], curr_right: right[1], prev_left: left[0], prev_right: right[0])
      met ? :holds : :does_not_hold
    end

    def indicator_specs
      [IndicatorSpec.left(self), IndicatorSpec.compare(self)].compact
    end

    # Whether it can tell where it stands before a day ends, and whether +bar+ holds what that takes.
    def reads_days_in_progress? = indicator_specs.all?(&:reads_days_in_progress?)
    def needs_range? = indicator_specs.any?(&:needs_range?)
    def readable_in_session_of?(asset) = reads_days_in_progress? && (!needs_range? || asset.day_is_session?)
    def readable_from?(bar) = indicator_specs.all? { |spec| spec.readable_from?(bar) }

    def condition_met?(curr_left:, curr_right:, prev_left: nil, prev_right: nil)
      Comparator.fetch(comparator).met?(curr_left: curr_left, curr_right: curr_right,
                                        prev_left: prev_left, prev_right: prev_right)
    end
  end
end
