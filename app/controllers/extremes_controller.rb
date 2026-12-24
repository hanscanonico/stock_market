# frozen_string_literal: true

class ExtremesController < ApplicationController
  include FollowsIndexes

  def index
    @page = Extremes::IndexPage.build
    follow(@page.indexes)
  end
end
