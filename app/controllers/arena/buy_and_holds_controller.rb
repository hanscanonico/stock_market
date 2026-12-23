# frozen_string_literal: true

module Arena
  # Whether the ready-made strategies beat holding, over every US stock with enough prices. Open to everyone.
  class BuyAndHoldsController < ApplicationController
    def show
      @page = Arena::BuyAndHoldPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
