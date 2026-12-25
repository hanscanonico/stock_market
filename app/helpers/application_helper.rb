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

  SUB_DOLLAR_PRECISION = 4 # the scale asset_values stores, so a $0.0001 penny stock does not read as $0.00

  def format_asset_price(value, currency, precision: 2, scale: value, **)
    return "—" if value.nil?

    precision = SUB_DOLLAR_PRECISION if scale.nonzero? && scale.abs < 1
    number_to_currency(value, unit: currency_unit(currency), precision: precision, **)
  end

  QUICK_SELECT_OPTIONS = [
    { label: "1M", period: 1.month },
    { label: "3M", period: 3.months },
    { label: "6M", period: 6.months },
    { label: "1Y", period: 1.year },
    { label: "2Y", period: 2.years },
    { label: "5Y", period: 5.years },
    { label: "10Y", period: 10.years },
    { label: "20Y", period: 20.years },
    { label: "30Y", period: 30.years }
  ].freeze

  QUICK_SELECT_AMOUNTS = [100, 200, 500, 1000].freeze

  def amount_quick_select(current_amount: nil, currency: "USD")
    render "shared/amount_quick_select",
           current_amount: current_amount,
           quick_select_amounts: QUICK_SELECT_AMOUNTS,
           currency: currency
  end

  def date_input_field(form:, field_name:, label_text:, value: nil)
    render "shared/date_input",
           form: form,
           field_name: field_name,
           label_text: label_text,
           field_value: value
  end

  def quick_select_buttons(max_period: nil)
    buttons = period_buttons(max_period)
    buttons << ytd_button
    buttons << all_button unless max_period
    safe_join(buttons, " ")
  end

  def pagy_items_per_page_select(pagy, item_name: "items", extra_params: {}, turbo_frame: nil)
    return "" unless pagy.options[:available_limits]

    current_limit = pagy.limit
    # The address can ask for a size of its own: listed too, so the menu shows the one in use.
    available_limits = pagy.options[:available_limits] | [current_limit]
    current_params = request.query_parameters.merge(extra_params).except(:page, :items)

    form_data = {}
    form_data[:turbo_frame] = turbo_frame if turbo_frame

    form_with url: request.path, method: :get, class: "pagy-items-form", data: form_data do |f|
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

  private

  def period_buttons(max_period)
    today = Date.current.iso8601
    options = filtered_options(max_period)
    options.map do |option|
      quick_btn(t("periods.#{option[:label]}"),
                start_date: option[:period].ago.to_date.iso8601,
                end_date: today)
    end
  end

  def filtered_options(max_period)
    return QUICK_SELECT_OPTIONS unless max_period

    QUICK_SELECT_OPTIONS.select { |o| o[:period] <= max_period }
  end

  def ytd_button
    today = Date.current.iso8601
    quick_btn(t("shared.quick_select.ytd"),
              start_date: Date.current.beginning_of_year.iso8601,
              end_date: today)
  end

  def all_button
    quick_btn(t("shared.quick_select.all"), start_date: "", end_date: "")
  end

  def quick_btn(label, start_date:, end_date:)
    content_tag(:button, label, type: "button", class: "quick-btn",
                                data: { action: "quick-select#select",
                                        start_date: start_date, end_date: end_date })
  end
end
