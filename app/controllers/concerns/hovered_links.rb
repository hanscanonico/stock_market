# frozen_string_literal: true

# Turbo asks for the page of a link while the pointer rests on it, and drops the answer if no click follows.
module HoveredLinks
  private

  def hovered? = request.headers["X-Sec-Purpose"] == "prefetch"
end
