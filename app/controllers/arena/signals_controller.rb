# frozen_string_literal: true

module Arena
  # What the ready-made strategies hold now, open to everyone.
  class SignalsController < ApplicationController
    def show
      @page = Arena::SignalsPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
