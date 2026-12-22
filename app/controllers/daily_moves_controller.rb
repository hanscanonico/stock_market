# frozen_string_literal: true

class DailyMovesController < ApplicationController
  def index
    @page = DailyMoves::IndexPage.build
  end
end
