# frozen_string_literal: true

module Arena
  # Whether the ready-made strategies picked better days than chance, open to everyone.
  class SkillOrLuckController < ApplicationController
    def show
      @page = Arena::SkillOrLuckPage.build
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
