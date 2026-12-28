# frozen_string_literal: true

module AlertLinksHelper
  # A visitor finds the form filled in after signing up. A member without an alert left is shown what Pro adds.
  def alert_link(text, path, **)
    return link_to(text, path, rel: "nofollow", data: { turbo_prefetch: false }, **) if alert_form_open?

    paywall_link_to(safe_join([text, tag.span(t("gates.badge_pro"), class: "badge badge-warning")], " "), **)
  end

  def alert_left? = alert_access == :open

  # Without an alert left, the form offers the free trial of Pro.
  def alert_form_open? = pro_trial_offered? || alert_left?

  # The same words on each example: its condition tells them apart for those who hear the page.
  def stock_alert_link(example)
    condition = tag.span(", #{t("stock_alerts.examples.#{example.key}.title")}", class: "visually-hidden")
    text = safe_join([t("stock_alerts.set"), condition])
    alert_link(text, new_indicator_alert_path(example.prefill), class: "btn btn-outline btn-sm")
  end

  # +on+ is the asset, by its symbol, when the text names one. +key+ is one of Indicators::ReadyAlert.
  def ready_alert_link(text, key, on: nil, **)
    alert_link(text, new_indicator_alert_path(**alert_asset(on), **Indicators::ReadyAlert.fetch(key)), **)
  end

  def price_alert_link(text, price, on:, **)
    alert_link(text, new_price_alert_path(**alert_asset(on), price: price), **)
  end

  # Under a sentence that names a price still to be reached.
  def level_alert(asset, price, shown)
    path = new_price_alert_path(asset_id: asset.id, price: price.to_f.round(2))
    tag.p(alert_link(t("alert_links.level", price: shown), path), class: "text-sm mt-2")
  end

  def cross_alert(asset, cross)
    path = new_indicator_alert_path(asset_id: asset.id, **Indicators::ReadyAlert.fetch(:"#{cross}_cross"))
    tag.p(alert_link(t("alert_links.#{cross}_cross"), path), class: "text-sm mt-2")
  end

  private

  def alert_asset(symbol) = { asset_id: symbol && Asset.where(symbol: symbol).pick(:id) }.compact

  # Counted once for all the links of a page.
  def alert_access
    @alert_access ||= Entitlement.alert_quota_left?(current_user) ? :open : :pro
  end
end
