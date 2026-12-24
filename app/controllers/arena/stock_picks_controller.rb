# frozen_string_literal: true

module Arena
  # What the Claude agents hold now and why, open to everyone.
  class StockPicksController < ApplicationController
    include QuoteRequests

    def show
      @page = Arena::StockPicksPage.build
      return redirect_to(arena_claude_path) if @page.nil?

      ask_as_the_page_opens { ask_for_list(@page.live) }
    end
  end
end
