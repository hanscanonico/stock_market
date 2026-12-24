# frozen_string_literal: true

module Arena
  # What the ready-made strategies hold now, open to everyone.
  class SignalsController < ApplicationController
    include QuoteRequests

    def show
      @page = Arena::SignalsPage.build
      return redirect_to arena_examples_path if @page.nil?

      ask_as_the_page_opens { ask_for_list(@page.now) }
    end
  end
end
