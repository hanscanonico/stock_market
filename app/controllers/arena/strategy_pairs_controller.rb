# frozen_string_literal: true

module Arena
  # Two ready-made strategies compared on every US stock with enough prices. Open to everyone.
  class StrategyPairsController < ApplicationController
    def show
      @page = Arena::StrategyPairPage.build(params.expect(:pair))
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
