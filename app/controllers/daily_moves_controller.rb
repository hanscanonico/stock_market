# frozen_string_literal: true

class DailyMovesController < ApplicationController
  include FollowsIndexes

  def index
    @page = DailyMoves::IndexPage.build
    follow(@page.indexes)
  end
end
