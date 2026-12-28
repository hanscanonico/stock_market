# frozen_string_literal: true

module Arena
  # Part of the home page: one tested idea, at the address of the page that tells the whole test.
  class TestedIdeasController < ApplicationController
    def show
      @idea = Arena::TestedIdea.build(Example.find_by_path(slug: params.expect(:slug), asset: params.expect(:asset)))
      raise ActiveRecord::RecordNotFound unless @idea
    end
  end
end
