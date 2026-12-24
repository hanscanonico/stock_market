# frozen_string_literal: true

module Arena
  # What the ready-made strategies made, open to everyone.
  class ExamplesController < ApplicationController
    include QuoteRequests

    def index
      @page = Arena::ExamplesPage.build
    end

    def show
      @page = Arena::ExamplePage.build(slug: params.expect(:slug), asset: request.path_parameters[:asset],
                                       viewer: current_user)
      ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
    end
  end
end
