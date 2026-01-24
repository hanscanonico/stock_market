# frozen_string_literal: true

module ApplicationHelper
  include Pagy::Frontend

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

  def amount_quick_select(current_amount: nil)
    render "shared/amount_quick_select", current_amount: current_amount, quick_select_amounts: QUICK_SELECT_AMOUNTS
  end

  def date_input_field(form:, field_name:, label_text:, value: nil)
    render "shared/date_input",
           form: form,
           field_name: field_name,
           label_text: label_text,
           field_value: value
  end

  def quick_select_links(path_helper:, base_params: {})
    link_options = { class: "quick-btn", data: { action: "click->quick-select#select" } }

    links = QUICK_SELECT_OPTIONS.map do |option|
      params = base_params.merge(
        start_date: option[:period].ago.to_date,
        end_date: Date.current
      )
      link_to option[:label], send(path_helper, params), link_options
    end

    # Add YTD
    ytd_params = base_params.merge(
      start_date: Date.current.beginning_of_year,
      end_date: Date.current
    )
    links << link_to("YTD", send(path_helper, ytd_params), link_options)

    # Add All
    links << link_to("All", send(path_helper, base_params), link_options)

    safe_join(links, " ")
  end

  def pagy_items_per_page_select(pagy, item_name: "items", extra_params: {})
    return "" unless pagy.vars[:limit_extra]

    current_limit = pagy.limit
    available_limits = pagy.vars[:limit_extra]
    current_params = request.query_parameters.merge(extra_params).except(:page, :items)

    form_with url: request.path, method: :get, local: true, class: "pagy-items-form", data: { turbo: false } do |f|
      # Preserve all current params except page and items
      current_params.each do |key, value|
        f.hidden_field key, value: value
      end

      content_tag :span, class: "pagy limit-selector" do
        concat f.label(:items, "Show #{item_name} per page:", class: "pagy-items-label")
        concat f.select(:items,
                        options_for_select(available_limits.map { |limit| [limit, limit] }, current_limit),
                        {},
                        {
                          class: "pagy-items-select",
                          onchange: "this.form.submit()"
                        })
      end
    end
  end
end
