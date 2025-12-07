# frozen_string_literal: true

module ApplicationHelper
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

  def date_input_field(form:, field_name:, label_text:, value: nil)
    render "shared/date_input",
           form: form,
           field_name: field_name,
           label_text: label_text,
           field_value: value
  end

  def quick_select_links(path_helper:, base_params: {}, use_js: false)
    link_options = { class: "quick-btn" }
    link_options[:data] = { quick_select_target: "link" } if use_js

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
end
