# frozen_string_literal: true

require "ostruct"

class ApplicationController < ActionController::Base
  include SimulationTracking

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Simple array pagination helper
  def paginate_array(array, page: 1, per_page: 25)
    page = [page.to_i, 1].max
    total_pages = (array.size.to_f / per_page).ceil
    page = [page, total_pages].min if total_pages.positive?

    offset = (page - 1) * per_page
    items = array[offset, per_page] || []

    OpenStruct.new( # rubocop:disable Style/OpenStructUse
      items: items,
      page: page,
      per_page: per_page,
      total_count: array.size,
      total_pages: total_pages,
      next_page: page < total_pages ? page + 1 : nil,
      prev_page: page > 1 ? page - 1 : nil
    )
  end
end
