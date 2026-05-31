# frozen_string_literal: true

module ScreenersHelper
  def sort_header_link(label, sort_key, screener)
    is_active = screener.sort == sort_key
    link_to label,
            screeners_path(request.query_parameters.merge("sort" => sort_key).except("page")),
            class: "sort-link #{'sort-link--active' if is_active}",
            data: { turbo_frame: "screener_results" }
  end
end
