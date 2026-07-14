# frozen_string_literal: true

module ArenaHelper
  def arena_return_class(value)
    return "" if value.nil?

    value.negative? ? "text-error" : "text-success"
  end
end
