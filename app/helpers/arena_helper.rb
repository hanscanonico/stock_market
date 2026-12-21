# frozen_string_literal: true

module ArenaHelper
  def arena_return_class(value)
    rounded = arena_rounded(value)
    return "" if rounded.nil? || rounded.zero?

    rounded.negative? ? "text-error" : "text-success"
  end

  # Signed, so a gain reads as one without its colour.
  def arena_pct(value)
    arena_signed(value) { |rounded| number_to_percentage(rounded, precision: 2) }
  end

  # The gap between two returns, in percentage points.
  def arena_points(value)
    arena_signed(value) { |rounded| t("arena.points", value: number_with_precision(rounded, precision: 2)) }
  end

  def arena_money(value)
    value ? number_to_currency(value, precision: 0) : "—"
  end

  def arena_beaten_note(agent_page)
    return if agent_page.settled_count.zero?

    t("arena.agent.beaten", count: agent_page.beaten_count, settled: agent_page.settled_count)
  end

  def arena_decision_badge_class(decision)
    decision.status_succeeded? ? "badge-success" : "badge-error"
  end

  private

  def arena_signed(value)
    rounded = arena_rounded(value)
    return "—" if rounded.nil?

    "#{'+' if rounded.positive?}#{yield rounded}"
  end

  # Adding 0 turns a negative zero into a plain one.
  def arena_rounded(value)
    value && (value.round(2) + 0)
  end
end
