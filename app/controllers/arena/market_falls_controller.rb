# frozen_string_literal: true

module Arena
  # What the ready-made strategies did when prices fell, open to everyone.
  class MarketFallsController < ApplicationController
    def show
      @page = Arena::MarketFallsPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
