# frozen_string_literal: true

class MilestonesController < ApplicationController
  include FollowsIndexes

  def index
    @page = Milestones::IndexPage.build
    follow(@page.markets)
  end
end
