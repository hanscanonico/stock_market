# frozen_string_literal: true

module Arena
  # What trading costs took from the ready-made strategies, open to everyone.
  class TradingCostsController < ApplicationController
    def show
      @page = Arena::TradingCostsPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
