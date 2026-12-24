# frozen_string_literal: true

module QuickSearchHelper
  # Read by screen readers, which don't see the list open.
  def quick_search_status(search)
    return t("quick_search.none", query: search.query) if search.assets.empty?

    t("quick_search.status", count: search.assets.size)
  end

  # Out of the tab order: the focus stays in the field, whose arrow keys move through the options.
  def quick_search_option(url, id:, html_class: nil, &)
    link_to(url, id: id, class: class_names("quick-search-option", html_class), role: "option", tabindex: -1,
                 aria: { selected: false }, data: { quick_search_target: "option" }, &)
  end
end
