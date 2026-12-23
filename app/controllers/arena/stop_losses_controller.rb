# frozen_string_literal: true

module Arena
  # Whether a stop-loss helped the ready-made strategies, open to everyone.
  class StopLossesController < ApplicationController
    def show
      @page = Arena::ExitLimitPage.build(:stop_loss)
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
