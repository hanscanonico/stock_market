# frozen_string_literal: true

class StatisticsController < ApplicationController
  include FollowsIndexes

  def index
    @page = Statistics::IndexPage.build
    follow(@page.indexes)
  end
end
