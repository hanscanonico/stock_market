# frozen_string_literal: true

module Arena
  # What the Claude agents hold now and why, open to everyone.
  class StockPicksController < ApplicationController
    def show
      @page = Arena::StockPicksPage.build
      redirect_to arena_claude_path if @page.nil?
    end
  end
end
