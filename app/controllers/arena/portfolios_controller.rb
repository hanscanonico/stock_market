# frozen_string_literal: true

module Arena
  # What well-known portfolios made, open to everyone.
  class PortfoliosController < ApplicationController
    def index
      @page = Arena::PortfoliosPage.build
      redirect_to arena_examples_path if @page.nil?
    end

    def show
      @page = Arena::PortfolioPage.build(slug: params.expect(:slug))
    end
  end
end
