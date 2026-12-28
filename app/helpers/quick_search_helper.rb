# frozen_string_literal: true

module QuickSearchHelper
  # Turbo caches the page as it was left, and the browser may keep what was typed.
  CLOSING = "click@document->quick-search#closeOutside focusin@document->quick-search#closeOutside " \
            "turbo:before-cache@document->quick-search#leave pagehide@window->quick-search#clear"

  def quick_search_data(url, submit: nil)
    { controller: "quick-search", quick_search_url_value: url, action: [CLOSING, submit].compact.join(" ") }
  end

  # Read by screen readers, which don't see the list open.
  def quick_search_status(search, none:)
    search.assets.any? ? t("quick_search.status", count: search.assets.size) : none
  end

  # Out of the tab order: the focus stays in the field, whose arrow keys move through the options.
  def quick_search_option(url, id:, html_class: nil, &)
    link_to(url, id: id, class: class_names("quick-search-option", html_class), role: "option", tabindex: -1,
                 aria: { selected: false }, data: { quick_search_target: "option" }, &)
  end
end
