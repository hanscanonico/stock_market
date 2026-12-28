# frozen_string_literal: true

module Arena
  # Part of the home page: one tested idea, at the address of the page that tells the whole test.
  class TestedIdeasController < ApplicationController
    def show
      idea = TestedIdea.find_by_path(slug: params.expect(:slug), asset: params.expect(:asset))
      raise ActiveRecord::RecordNotFound unless idea

      render partial: "idea", formats: :html, locals: { idea: idea }
    end

    def stocks
      search = Assets::QuickSearch.new(params.permit(:q)[:q], among: TestedIdea.searchable)
      response.headers["X-Robots-Tag"] = "noindex"
      render partial: "stocks", formats: :html, locals: { search: search, slug: params.expect(:slug) }
    end
  end
end
