# frozen_string_literal: true

module Arena
  # Whether the Claude agents beat the S&P 500, open to everyone.
  class ClaudeController < ApplicationController
    def show
      @page = Arena::ClaudePage.build
    end
  end
end
