# frozen_string_literal: true

module Arena
  # Whether one year's best strategy does best again the next, open to everyone.
  class LastYearsBestsController < ApplicationController
    def show
      @page = Arena::LastYearsBestPage.build
      redirect_to arena_examples_path if @page.nil? || @page.total.zero?
    end
  end
end
