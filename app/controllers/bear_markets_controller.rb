# frozen_string_literal: true

class BearMarketsController < ApplicationController
  include FollowsIndexes

  def index
    @page = BearMarkets::IndexPage.build
    follow(@page.indexes)
  end
end
