# frozen_string_literal: true

module Arena
  # The ready-made strategies ranked over every asset, open to everyone.
  class BestStrategiesController < ApplicationController
    def show
      @page = Arena::BestStrategyPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
