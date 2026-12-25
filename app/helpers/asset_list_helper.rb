# frozen_string_literal: true

module AssetListHelper
  include Assets::NameLines

  # The column that each order follows, and which way.
  ARIA_SORTS = { "rises" => %w[day descending], "falls" => %w[day ascending], "name" => %w[name ascending] }.freeze

  # Categories, orders and searches are other ways into the same list, whose pages have an address each.
  def list_seo(page)
    name = page.home? ? "homepage" : "instruments"
    number = page.pagy.page if page.plain? && page.pagy.page > 1
    { title: list_title(page), description: t("seo.#{name}.description"), canonical: root_url(page: number),
      noindex: page.query.present? || page.order.sort.present? }
  end

  def list_title(page)
    return t("seo.homepage.title") if page.home?

    title = page.query || page.category != "all" ? list_heading(page) : t("seo.instruments.title")
    return title if page.pagy.page == 1

    t("assets.index.numbered", title: title, number: page.pagy.page)
  end

  def list_heading(page)
    return t("assets.index.results", count: page.pagy.count, query: page.query) if page.query

    t("assets.index.headings.#{page.category}")
  end

  def list_path(page, **changes)
    asked = { search: page.query, category: page.category, sort: page.order.sort, **changes }
    instruments_path(asked.reject { |name, value| name == :category && value == "all" })
  end

  # The +sort+ nil is the order that comes without asking for one.
  def list_order_link(page, sort)
    name = sort || page.order.default
    text = phone_label(t("assets.index.order.#{name}"), t("assets.index.order_short.#{name}"))
    link_to text, list_path(page, sort: sort),
            id: "list-order-#{sort || 'default'}", class: "tab-link", rel: ("nofollow" if sort),
            aria: { current: ("true" if page.order.sort == sort) },
            data: { turbo_frame: page.frame, keep_focus_target: ("fallback" unless sort) }
  end

  def sortable_header(column, order, **)
    sorted, direction = ARIA_SORTS[order&.sort]
    tag.th(t("assets.index.table.#{column}"), scope: "col", aria: { sort: (direction if sorted == column) }, **)
  end

  def list_order_note(order)
    return t("assets.index.order_note.by_change") if order.by_change?

    t("assets.index.order_note.most_traded") if order.name == "most_traded"
  end

  def empty_list_text(page)
    return t("assets.index.empty.search") if page.query
    return t("assets.index.empty.data") if page.category == "all"

    t("assets.index.empty.category", category: category_display_name(page.category))
  end
end
