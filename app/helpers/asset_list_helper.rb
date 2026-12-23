# frozen_string_literal: true

module AssetListHelper
  SORT_MARKS = { "rises" => "↓", "falls" => "↑" }.freeze
  ARIA_SORTS = { "rises" => "descending", "falls" => "ascending" }.freeze

  def symbol_sort_header(order, path, turbo_frame)
    column = t("assets.index.table.symbol")
    return tag.th(column, scope: "col") unless order.sort

    tag.th(sort_link(column, path, id: "sort-by-symbol", title: t("assets.index.sort.symbol", column: column),
                                   data: { turbo_frame: turbo_frame }), scope: "col")
  end

  def change_sort_header(order, path, turbo_frame)
    column = t("assets.index.table.daily_change")
    mark = tag.span(SORT_MARKS.fetch(order.sort, "↕"), class: "sort-mark", aria: { hidden: true })
    link = sort_link(safe_join([column, mark], " "), path,
                     id: "sort-by-change", title: t("assets.index.sort.#{order.next_sort}", column: column),
                     data: { turbo_frame: turbo_frame, keep_focus_target: "fallback" })
    tag.th(link, scope: "col", aria: { sort: ARIA_SORTS.fetch(order.sort, "none") })
  end

  private

  def sort_link(text, path, **) = link_to(text, path, class: "sort-link", rel: "nofollow", **)
end
