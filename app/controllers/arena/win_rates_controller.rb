# frozen_string_literal: true

module Arena
  # Whether winning often made the ready-made strategies more money, open to everyone.
  class WinRatesController < ApplicationController
    def show
      @page = Arena::WinRatePage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
