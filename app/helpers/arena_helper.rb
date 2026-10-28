# frozen_string_literal: true

module ArenaHelper
  def arena_return_class(value)
    return "" if value.nil?

    value.negative? ? "text-error" : "text-success"
  end

  def arena_decision_badge_class(decision)
    decision.status_succeeded? ? "badge-success" : "badge-error"
  end
end
