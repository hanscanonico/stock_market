# frozen_string_literal: true

class YearlyFallsController < ApplicationController
  include FollowsIndexes

  def index
    @page = YearlyFalls::IndexPage.build
    follow(@page.indexes)
  end
end
