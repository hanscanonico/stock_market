# frozen_string_literal: true

module MarketEventsHelper
  def market_event_text(event, form)
    t("market_events.events.#{event.kind}.#{event.direction}.#{form}", size: event.size)
  end

  def market_event_options(selected)
    groups = MarketEvent::ALL.group_by(&:kind).map do |kind, events|
      [t("market_events.groups.#{kind}"), events.map { |event| [market_event_text(event, :label), event.slug] }]
    end
    grouped_options_for_select(groups, selected&.slug)
  end

  # A new asset joins the list the next day.
  def market_event_asset_options(symbol)
    options = Rails.cache.fetch(["market_events/assets", I18n.locale, Date.current], expires_in: 1.day) do
      asset_picker_options(MarketEvents::IndexPage.assets.in_search_order)
    end
    options_for_select(options, symbol)
  end

  def market_event_question(asset, event, key: :question)
    t("market_events.index.#{key}", name: asset.name_in_text.upcase_first, event: market_event_text(event, :label))
  end

  # The share of cases beside that of any day, or only how many cases there are when they are too few for a share.
  def market_event_cell(row, event)
    cell = row.cell(event)
    question = tag.span(market_event_question(row.asset, event, key: :question_figure), class: "visually-hidden")
    link = link_to(question + market_event_figure(cell), market_event_path(row.asset.symbol, event), class: "underline")
    return link unless cell&.share

    total = t("market_events.index.table.of", total: number_with_delimiter(cell.count))
    any = t("market_events.index.table.any", any: whole_percent(cell.any))
    after = tag.span(t("market_events.index.table.after_any"), class: "visually-hidden")
    safe_join([link, total, tag.span(safe_join([any, after], " "), class: "period-table-note")], " ")
  end

  def market_event_figure(cell)
    return t("market_events.index.table.see") unless cell

    cell.share ? whole_percent(cell.share) : t("market_events.index.table.cases", count: cell.count)
  end

  def market_event_title(asset, event)
    t("market_events.show.title", name: asset.name_in_text, event: market_event_text(event, :past))
  end

  def market_event_seo_values(page)
    { name: page.asset.name_in_text, event: market_event_text(page.event, :past), year: page.first_date.year }
  end

  def market_event_seo(page)
    unless page.answered?
      return { title: market_event_title(page.asset, page.event), description: t("market_events.seo.description") }
    end

    values = market_event_seo_values(page)
    { title: t("market_events.seo.show_title", **values),
      description: t("market_events.seo.show_description", **values) }
  end

  def market_event_count(page)
    values = market_event_seo_values(page)
    return t("market_events.show.never", **values, name: values[:name].upcase_first) if page.cases.empty?

    t("market_events.show.cases", count: page.cases.size, **values)
  end

  # The count of cases, then how often a month later was higher, or why no share is given.
  def market_event_answer(page)
    return market_event_count(page) if page.cases.empty?

    safe_join([market_event_count(page), page.enough? ? market_event_month(page) : t("market_events.show.few")], " ")
  end

  def market_event_month(page)
    row = page.headline
    return t("market_events.show.month_unknown") unless row.enough?

    t("market_events.show.month_html", share: market_event_rises(row.cases), any: market_event_rises(row.any))
  end

  def market_event_chance(row)
    chance = row.chance
    line = t("market_events.show.chance.#{chance.higher? ? 'high' : 'low'}",
             draws: number_with_delimiter(MarketEvents::Chance::DRAWS), count: number_with_delimiter(row.cases.total),
             share: market_event_share(chance))
    safe_join([line, t("market_events.show.chance.#{chance.rare? ? 'rare' : 'common'}")], " ")
  end

  def market_event_share(chance) = article_percent(chance.share, signed: false)

  def market_event_horizon(row) = t("market_events.show.short_horizons.#{row.horizon}")

  def market_event_rises(outcome) = whole_percent(outcome.rise_share)

  def market_event_chart_words(page)
    rows = page.shown_rows.map do |row|
      [market_event_horizon(row), article_percent(row.cases.change), article_percent(row.any.change)]
    end
    { title: t("market_events.show.chart.title"), label: t("market_events.show.chart.label", name: page.name),
      series: [t("market_events.show.chart.cases"), t("market_events.show.chart.any")],
      rows: rows, short_names: rows.map(&:first) }
  end

  def market_event_now(page)
    return t("market_events.show.now.again", date: l(page.as_of, format: :session)) if page.again

    t("market_events.show.now.last", date: l(page.last_case.date, format: :session), count: page.sessions_since_last)
  end

  def market_event_alert(page)
    return unless page.still_priced?

    alert = page.alert
    return tag.p(t("market_events.show.alert.none"), class: "text-muted text-sm mt-2") unless alert
    if alert.passed
      return tag.p(t("market_events.show.alert.passed", price: instrument_price(page.asset, alert.price)),
                   class: "text-muted text-sm mt-2")
    end

    tag.p(alert_link(*market_event_alert_link(page, alert), class: "btn btn-primary"), class: "mt-4")
  end

  private

  def market_event_alert_link(page, alert)
    asset = page.asset
    if alert.settings
      return [t("market_events.show.alert.next"), new_indicator_alert_path(asset_id: asset.id, **alert.settings)]
    end

    price = alert.price.round(price_decimals(asset, alert.price))
    text = t("market_events.show.alert.#{page.event.kind}.#{page.event.direction}",
             price: instrument_price(asset, price), size: page.event.size)
    [text, new_price_alert_path(asset_id: asset.id, price: price)]
  end
end
