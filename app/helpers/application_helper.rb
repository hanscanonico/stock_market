# frozen_string_literal: true

module ApplicationHelper
  CURRENCY_UNITS = {
    "USD" => "$", "EUR" => "€", "GBP" => "£", "JPY" => "¥",
    "AUD" => "A$", "CAD" => "C$", "CHF" => "Fr", "HKD" => "HK$",
    "KRW" => "₩", "INR" => "₹", "BRL" => "R$", "MXN" => "MX$",
    "SEK" => "kr", "SGD" => "S$", "TWD" => "NT$", "NOK" => "kr",
    "DKK" => "kr", "NZD" => "NZ$", "PLN" => "zł", "CNY" => "CN¥"
  }.freeze

  # French writes the first of a month "1er".
  def written_date(date, format: :session)
    l(date, format: format).sub(/\A1 /, "1er ")
  end

  def alerts_nav_path = user_signed_in? ? indicator_alerts_path : stock_alerts_path

  # +about+ is one line on what the page does, which the menu of a phone has room for.
  def nav_link_to(label, about, path, active:, **)
    classes = ["navbar-link", ("active" if active)].compact.join(" ")
    aria = active ? { "aria-current": "page" } : {}
    words = safe_join([tag.span(label), tag.span(about, class: "navbar-link-about")], " ")
    link_to(words, path, class: classes, **aria, **)
  end

  def phone_label(label, short)
    safe_join([tag.span(label, class: "hidden-mobile"), tag.span(short, class: "hidden-desktop")], " ")
  end

  # The same words on each item of a list: +item+ tells them apart for those who hear the page.
  def words_on(item, words)
    safe_join([words, tag.span(", #{item}", class: "visually-hidden")])
  end

  def line_of_links(label, links)
    tag.p(safe_join([label, safe_join(links, ", ")], " "), class: "text-muted text-sm mt-1")
  end

  def google_sign_in_enabled?
    Devise.omniauth_configs.key?(:google_oauth2)
  end

  def chart_library_preload_tags
    javascript_module_preload_tag(asset_path("chart.js.js"), asset_path("chartjs-plugin-zoom.js"))
  end

  def site_stylesheet = Rails.configuration.x.joined_stylesheet.presence || :app

  def currency_unit(currency_code)
    CURRENCY_UNITS.fetch(currency_code.to_s.upcase, currency_code.to_s)
  end

  def format_asset_price(value, currency, precision: 2, scale: value, **)
    return "—" if value.nil?

    precision = SmallNumber.decimals(value, scale: scale) if scale.nonzero? && scale.abs < 1
    number_to_currency(value, unit: currency_unit(currency), precision: precision, **)
  end

  # Rails groups the digits of amounts of money only.
  def grouped_number(value, precision: 2, **)
    number_with_precision(value, precision: precision, delimiter: t("number.format.delimiter"), **)
  end

  def grouped_percent(value, precision: 2)
    number_to_percentage(value, precision: precision, delimiter: t("number.format.delimiter"))
  end

  # A number field shows nothing for a text, and 350.0 for 350.
  def typed_number(value)
    return if value.nil?

    number_with_precision(value, precision: 8, strip_insignificant_zeros: true, separator: ".", delimiter: "")
  end

  def date_input_field(form:, field_name:, label_text:, value: nil)
    render "shared/date_input",
           form: form,
           field_name: field_name,
           label_text: label_text,
           field_value: value
  end
end
