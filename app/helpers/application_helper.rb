# frozen_string_literal: true

module ApplicationHelper
  CURRENCY_UNITS = {
    "USD" => "$", "EUR" => "€", "GBP" => "£", "JPY" => "¥",
    "AUD" => "A$", "CAD" => "C$", "CHF" => "Fr", "HKD" => "HK$",
    "KRW" => "₩", "INR" => "₹", "BRL" => "R$", "MXN" => "MX$",
    "SEK" => "kr", "SGD" => "S$", "TWD" => "NT$", "NOK" => "kr",
    "DKK" => "kr", "NZD" => "NZ$", "PLN" => "zł", "CNY" => "CN¥"
  }.freeze

  def alerts_nav_path = user_signed_in? ? indicator_alerts_path : stock_alerts_path

  def nav_link_to(label, path, active:, **)
    classes = ["navbar-link", ("active" if active)].compact.join(" ")
    aria = active ? { "aria-current": "page" } : {}
    link_to(label, path, class: classes, **aria, **)
  end

  def phone_label(label, short)
    safe_join([tag.span(label, class: "hidden-mobile"), tag.span(short, class: "hidden-desktop")], " ")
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

  # A page of a list far down comes back to its +section+. Its links forget the page of another list beside it:
  # together, two lists would make an address for each pair of pages.
  def pager_nav(pagy, id:, section: nil)
    own_key = pagy.options[:page_key]
    pagy.series_nav(id: id, fragment: section,
                    querify: ->(query) { query.delete_if { |key, _| key.end_with?("page") && key != own_key } })
  end

  def pagy_items_per_page_select(pagy, item_name: "items", extra_params: {}, turbo_frame: nil, section: nil)
    limits = pagy.options[:available_limits]
    return "" if limits.nil? || (pagy.pages == 1 && pagy.count <= limits.min)

    # Turbo loses the section of a form's address.
    form_with url: [request.path, section].compact.join("#"), method: :get, class: "pagy-items-form",
              data: { turbo_frame: turbo_frame, turbo: (false if section) } do |f|
      hidden_fields = request.query_parameters.merge(extra_params).except(:page, :items)
                             .map { |key, value| f.hidden_field(key, value: value) }

      tag.span(class: "pagy limit-selector") do
        label = f.label(:items, t("shared.pagination.show_per_page", item_name: item_name), class: "pagy-items-label")
        safe_join([*hidden_fields, label, items_select(f, limits, pagy.limit)])
      end
    end
  end

  private

  # The address can ask for a size of its own: listed too, so the menu shows the one in use.
  def items_select(form, limits, current)
    form.select(:items, options_for_select((limits | [current]).sort, current), {},
                class: "pagy-items-select", onchange: "this.form.requestSubmit()")
  end
end
