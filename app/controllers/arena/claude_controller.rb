# frozen_string_literal: true

module Arena
  # Whether the Claude agents beat the S&P 500, open to everyone.
  class ClaudeController < ApplicationController
    include QuoteRequests

    def show
      @page = Arena::ClaudePage.build
      ask_as_the_page_opens { ask_for_list(@page.running.live) }
    end
  end
end
