# frozen_string_literal: true

# The search box of the header: suggestions while someone types, then the page they asked for.
class SearchesController < ApplicationController
  def show
    @search = Assets::QuickSearch.new(params.permit(:q)[:q])
    response.headers["X-Robots-Tag"] = "noindex"
    redirect_to @search.answer ? instrument_path(@search.answer.symbol) : results_path unless turbo_frame_request?
  end

  private

  def results_path = instruments_path(search: @search.query.presence)
end
