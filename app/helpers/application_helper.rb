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

  def google_sign_in_enabled?
    Devise.omniauth_configs.key?(:google_oauth2)
  end

  def chart_library_preload_tags
    javascript_module_preload_tag(asset_path("chart.js.js"), asset_path("chartjs-plugin-zoom.js"))
  end

  def currency_unit(currency_code)
    CURRENCY_UNITS.fetch(currency_code.to_s.upcase, currency_code.to_s)
  end

  SUB_DOLLAR_PRECISION = 4 # so a $0.0001 penny stock does not read as $0.00

  def format_asset_price(value, currency, precision: 2, scale: value, **)
    return "—" if value.nil?

    precision = needed_decimals(value, sub_dollar_decimals(scale)) if scale.nonzero? && scale.abs < 1
    number_to_currency(value, unit: currency_unit(currency), precision: precision, **)
  end

  # A number field shows nothing for a text, and 350.0 for 350.
  def typed_number(value)
    return if value.nil?

    number_with_precision(value, precision: 8, strip_insignificant_zeros: true, separator: ".", delimiter: "")
  end

  # Four, or those of four significant digits: $0.003157, not $0.0032. chart_figures.js does the same.
  def sub_dollar_decimals(price) = SUB_DOLLAR_PRECISION - [price.to_d.exponent, 0].min

  # A zero past the fourth decimal says nothing: $0.0001, not $0.0001000.
  def needed_decimals(value, most) = value.to_d.round(most).scale.clamp([most, SUB_DOLLAR_PRECISION].min, most)

  def date_input_field(form:, field_name:, label_text:, value: nil)
    render "shared/date_input",
           form: form,
           field_name: field_name,
           label_text: label_text,
           field_value: value
  end

  def pagy_items_per_page_select(pagy, item_name: "items", extra_params: {}, turbo_frame: nil)
    limits = pagy.options[:available_limits]
    return "" if limits.nil? || (pagy.pages == 1 && pagy.count <= limits.min)

    current_limit = pagy.limit
    # The address can ask for a size of its own: listed too, so the menu shows the one in use.
    available_limits = limits | [current_limit]
    current_params = request.query_parameters.merge(extra_params).except(:page, :items)

    form_with url: request.path, method: :get, class: "pagy-items-form", data: { turbo_frame: turbo_frame } do |f|
      hidden_fields = current_params.map do |key, value|
        f.hidden_field key, value: value
      end

      content_tag :span, class: "pagy limit-selector" do
        concat safe_join(hidden_fields)
        concat f.label(:items, t("shared.pagination.show_per_page", item_name: item_name), class: "pagy-items-label")
        concat f.select(:items,
                        options_for_select(available_limits.sort, current_limit),
                        {},
                        {
                          class: "pagy-items-select",
                          onchange: "this.form.requestSubmit()"
                        })
      end
    end
  end
end
