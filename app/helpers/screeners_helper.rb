# frozen_string_literal: true

module ScreenersHelper
  def sort_header_link(label, sort_key, screener)
    is_active = screener.sort == sort_key
    link_to label,
            screeners_path(request.query_parameters.compact_blank.merge("sort" => sort_key).except("page")),
            id: "screener-order-#{sort_key}", class: "sort-link #{'sort-link--active' if is_active}",
            aria: { current: is_active || nil },
            data: { turbo_frame: "screener_results",
                    action: "turbo:click->chosen-order#choose", chosen_order_sort_param: sort_key,
                    keep_focus_target: ("fallback" if sort_key == Screeners::IndexPage::SORT_OPTIONS.first) }
  end

  def sorted_heading(screener, *sort_keys, **, &)
    tag.th(scope: "col", aria: { sort: ("ascending" if sort_keys.include?(screener.sort)) }, **, &)
  end

  def ready_screens_note(session_date, list, values_now: nil)
    [t("ready_screens.session", date: l(session_date, format: :session)), list_price_note(list),
     (t("screen_values.rsi_note") if values_now&.followed?)].compact.join(" ")
  end

  def new_matches_link(new_matches, text: "new_matches.link")
    return if new_matches.rows.empty?

    link_to t(text, count: new_matches.rows.size), "#new_matches", data: { turbo: false }
  end

  def no_new_matches(new_matches) = t(new_matches.started? ? "new_matches.none" : "new_matches.closed")

  def screen_results_note(results, list, values_now)
    note = values_now.followed? ? "screen_values.note" : "screener.results.at_the_close"
    [list_price_note(list), t(note, date: l(results.pluck(:bar_date).max, format: :session))].join(" ")
  end

  def live_scan_attributes(scan, criteria)
    asked = { symbols: scan.list.symbols, near: scan.new_matches.symbols }.transform_values { it.join(",") }
    live_list_attributes(scan, url: path_with_criteria(live_screen_path, asked.merge(criteria)))
  end

  # The value of the last close, and under it the one at the current price.
  def match_value(match, values_now)
    closing = value_past(values_now.threshold, match[:value])
    safe_join([closing, screen_value_now_tag(match[:asset], values_now)], " ")
  end

  # Names the value an email gives, as the condition may start with the price instead.
  def match_measure(screener, value)
    t("alerts.measure", name: alert_left_label(screener), value: value_past(screener.threshold, value))
  end

  def value_past(threshold, value)
    grouped_number(value, precision: SmallNumber.decimals_beside(threshold, value)) if value
  end

  def screen_value(now) = grouped_number(now.value, precision: now.digits)

  # The route helpers would take an indicator's own settings, under :params, for parameters of the address.
  def path_with_criteria(path, criteria) = "#{path}?#{criteria.to_query}"

  # Kept empty until there is a value, for the refreshes to fill.
  def screen_value_now_tag(asset, values_now)
    tag.span(screen_value_now(values_now.for(asset)), id: dom_id(asset, :value_now), class: "asset-table-price-date")
  end

  def screen_value_now(now)
    return if now.nil?

    value = screen_value(now)
    value = t("screen_values.no_longer", value: value) unless now.holds
    safe_join([tag.span("#{t('screen_values.now')} ", class: "visually-hidden-mobile"), value])
  end
end
