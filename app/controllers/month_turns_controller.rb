# frozen_string_literal: true

class MonthTurnsController < ApplicationController
  include FollowsIndexes

  def index
    @page = MonthTurns::IndexPage.build
    follow(@page.indexes)
  end
end
