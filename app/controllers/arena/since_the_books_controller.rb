# frozen_string_literal: true

module Arena
  # Famous strategies before and since the text that made them known, open to everyone.
  class SinceTheBooksController < ApplicationController
    def show
      @page = Arena::SinceTheBookPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
