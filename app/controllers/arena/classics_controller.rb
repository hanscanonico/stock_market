# frozen_string_literal: true

module Arena
  # What the well-known strategies of one kind made, open to everyone.
  class ClassicsController < ApplicationController
    def index
      @page = Arena::ClassicsPage.build(self.class::KIND)
      redirect_to arena_examples_path if @page.nil?
    end

    def show
      @page = Arena::ClassicPage.build(self.class::KIND, slug: params.expect(:slug))
    end
  end
end
