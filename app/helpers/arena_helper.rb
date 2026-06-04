# frozen_string_literal: true

module ArenaHelper
  # CSS class coloring a return value (green up / red down).
  def arena_return_class(value)
    return "" if value.nil?

    value.negative? ? "text-error" : "text-success"
  end
end
