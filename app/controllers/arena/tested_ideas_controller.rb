# frozen_string_literal: true

module Arena
  # Part of the home page and of the guides: one tested idea, at the address of the page that tells the whole test.
  class TestedIdeasController < ApplicationController
    def show
      slug, asset = params.expect(:slug, :asset)
      idea = TestedIdea.find_by_path(slug: slug, asset: asset, frame: request.headers["Turbo-Frame"])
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
