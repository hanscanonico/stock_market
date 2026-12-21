# frozen_string_literal: true

module ArenaHelper
  def arena_return_class(value)
    return "" if value.nil? || value.zero?

    value.negative? ? "text-error" : "text-success"
  end

  # Signed, so a gain and an edge read the same way without their colour.
  def arena_pct(value, precision: 2)
    return "—" if value.nil?

    "#{'+' if value.positive?}#{number_to_percentage(value, precision: precision)}"
  end

  # The gap between two returns, in percentage points.
  def arena_points(value)
    return "—" if value.nil?

    t("arena.points", value: "#{'+' if value.positive?}#{number_with_precision(value, precision: 2)}")
  end

  def arena_decision_badge_class(decision)
    decision.status_succeeded? ? "badge-success" : "badge-error"
  end
end
