# frozen_string_literal: true

module Arena
  # What the ready-made strategies made, open to everyone and renewed every week.
  class ExamplesController < ApplicationController
    def index
      @page = Arena::ExamplesPage.build
    end

    def show
      @page = Arena::ExamplePage.build(slug: params.expect(:slug), asset: request.path_parameters[:asset])
    end
  end
end
