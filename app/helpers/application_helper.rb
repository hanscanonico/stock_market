# frozen_string_literal: true

module ApplicationHelper
  include Pagy::Frontend

  CURRENCY_UNITS = {
    "USD" => "$", "EUR" => "€", "GBP" => "£", "JPY" => "¥",
    "AUD" => "A$", "CAD" => "C$", "CHF" => "Fr", "HKD" => "HK$",
    "KRW" => "₩", "INR" => "₹", "BRL" => "R$", "MXN" => "MX$",
    "SEK" => "kr", "SGD" => "S$", "TWD" => "NT$", "NOK" => "kr",
    "DKK" => "kr", "NZD" => "NZ$", "PLN" => "zł"
  }.freeze

  def currency_unit(currency_code)
    CURRENCY_UNITS.fetch(currency_code.to_s.upcase, currency_code.to_s)
  end

  def format_asset_price(value, currency, precision: 2)
    return "—" if value.nil?

    number_to_currency(value, unit: currency_unit(currency), precision: precision)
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

  def quick_select_buttons
    today = Date.current.iso8601

    buttons = QUICK_SELECT_OPTIONS.map do |option|
      content_tag(:button, option[:label],
                  type: "button",
                  class: "quick-btn",
                  data: {
                    action: "quick-select#select",
                    start_date: option[:period].ago.to_date.iso8601,
                    end_date: today
                  })
    end

    # Add YTD
    buttons << content_tag(:button, t("shared.quick_select.ytd"),
                           type: "button",
                           class: "quick-btn",
                           data: {
                             action: "quick-select#select",
                             start_date: Date.current.beginning_of_year.iso8601,
                             end_date: today
                           })

    # Add All (empty dates)
    buttons << content_tag(:button, t("shared.quick_select.all"),
                           type: "button",
                           class: "quick-btn",
                           data: {
                             action: "quick-select#select",
                             start_date: "",
                             end_date: ""
                           })

    safe_join(buttons, " ")
  end

  def pagy_items_per_page_select(pagy, item_name: "items", extra_params: {}, turbo_frame: nil)
    return "" unless pagy.vars[:limit_extra]

    current_limit = pagy.limit
    available_limits = pagy.vars[:limit_extra]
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
                        options_for_select(available_limits.map { |limit| [limit, limit] }, current_limit),
                        {},
                        {
                          class: "pagy-items-select",
                          onchange: "this.form.requestSubmit()"
                        })
      end
    end
  end
end
