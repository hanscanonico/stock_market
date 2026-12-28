# frozen_string_literal: true

module SectionsHelper
  # Named in the list that shared/sections puts before them.
  def section_title(name, path = nil)
    id = name.parameterize
    content_for(:sections) { tag.li(link_to(name, "##{id}", data: { turbo: false })) }
    tag.h2(path ? link_to(name, path) : name, id:, class: "mt-6")
  end
end
