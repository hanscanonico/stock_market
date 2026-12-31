# frozen_string_literal: true

class WallStreetForecastsController < ApplicationController
  include FollowsIndexes

  def index
    @page = WallStreetForecasts::IndexPage.build
    follow(@page.indexes)
  end
end
