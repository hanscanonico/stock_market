# frozen_string_literal: true

module Arena
  # Whether selling at a set gain helped the ready-made strategies, open to everyone.
  class TakeProfitsController < ApplicationController
    def show
      @page = Arena::ExitLimitPage.build(:take_profit)
      redirect_to arena_examples_path if @page.nil?
    end
  end
end
