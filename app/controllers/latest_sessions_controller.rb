# frozen_string_literal: true

class LatestSessionsController < ApplicationController
  include FollowsIndexes

  def index
    @page = LatestSessions::IndexPage.build
    follow(@page.markets)
  end
end
