# frozen_string_literal: true

class StreaksController < ApplicationController
  include FollowsIndexes

  def index
    @page = Streaks::IndexPage.build
    follow(@page.indexes)
  end
end
