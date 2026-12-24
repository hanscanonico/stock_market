# frozen_string_literal: true

class AverageCrossesController < ApplicationController
  include FollowsIndexes

  def index
    @page = AverageCrosses::IndexPage.build
    follow(@page.indexes)
  end
end
