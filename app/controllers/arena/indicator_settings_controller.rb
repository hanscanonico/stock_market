# frozen_string_literal: true

module Arena
  # Whether the usual periods and levels of indicators are the best ones, open to everyone.
  class IndicatorSettingsController < ApplicationController
    def show
      @page = Arena::IndicatorSettingsPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
