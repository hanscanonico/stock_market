# frozen_string_literal: true

class FedChairsController < ApplicationController
  include FollowsIndexes

  def index
    @page = FedChairs::IndexPage.build
    follow(@page.indexes)
  end
end
