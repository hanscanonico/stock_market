# frozen_string_literal: true

module Arena
  # Whether a stop-loss helped the ready-made strategies, open to everyone.
  class StopLossesController < ApplicationController
    def show
      @page = Arena::StopLossPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
