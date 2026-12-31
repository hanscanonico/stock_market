# frozen_string_literal: true

module IposHelper
  RITTER_TABLES = "https://site.warrington.ufl.edu/ritter/files/IPOs-long-run-returns-on-IPOs.pdf"

  def ipo_change(growth, precision: 1) = article_percent(growth && ((growth - 1) * 100), precision: precision)
  def ipo_percent(change) = article_percent(change * 100)
  def ipo_sessions(count) = t("ipos.sessions", count: count)
  def ipo_price(price) = article_money(price, precision: 2)
  def ipo_day(date) = l(date, format: t("ipos.list.day"))

  def ipo_answer(page)
    standing = page.standing
    listing = standing.listing
    safe_join([t("ipos.answer.first_close_html", name: page.called(listing),
                                                 date: l(listing.first_day, format: :session),
                                                 price: ipo_price(listing.first_close)),
               t("ipos.answer.since", sessions: ipo_sessions(standing.age),
                                      last: l(standing.last_date, format: :session),
                                      change: ipo_percent(standing.change), index: ipo_percent(standing.index_change)),
               ipo_compared(standing)], " ")
  end

  def ipo_compared(standing)
    return t("ipos.answer.none") if standing.earlier.empty?

    t("ipos.answer.compared", count: standing.earlier.size, better: t("ipos.answer.better", count: standing.better),
                              middle: ipo_percent(standing.middle))
  end

  def ipo_unshown(page)
    unshown = page.unshown
    t("ipos.unshown.#{unshown.reason}", name: unshown.name || t("ipos.unshown.asked"), shown: page.called(page.chosen))
  end

  def ipo_reading(reading, name)
    [t("ipos.chart.session", count: reading.session),
     t("ipos.chart.chosen", name: name, change: ipo_change(reading.chosen)),
     t("ipos.chart.middle", change: ipo_change(reading.middle))]
  end

  def ipo_option(page, listing)
    [t("ipos.choose.option", name: page.menu_name(listing), date: l(listing.first_day, format: "%b %Y")),
     listing.symbol]
  end

  def ipo_sort_link(page, key)
    active = page.sort == key
    link_to t("ipos.list.columns.#{key}"), ipos_path(stock: page.chosen&.symbol, sort: key, anchor: "list"),
            class: class_names("sort-link", "sort-link--active": active), aria: { current: active || nil }
  end

  def ipo_sorted_heading(page, *keys, &)
    order = (page.sort == "name" ? "ascending" : "descending") if keys.include?(page.sort)
    wide = keys.intersect?(Ipos::IndexPage::WIDE_ONLY)
    tag.th(scope: "col", class: ("ipo-list-wide" if wide), aria: { sort: order }, &)
  end

  def ipo_listing_note(listing)
    [listing.symbol, (t("ipos.list.listed_as", name: listing.listed_as) if listing.listed_as),
     (t("ipos.list.returned.#{listing.returned}") if listing.returned)].compact.join(" · ")
  end
end
