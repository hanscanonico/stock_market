# frozen_string_literal: true

module Arena
  class LettersController < ApplicationController
    def show
      @page = Arena::LettersPage.build(month: params.expect(:month))
    end
  end
end
