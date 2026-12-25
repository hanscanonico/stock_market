# frozen_string_literal: true

class QuartersController < ApplicationController
  include FollowsIndexes

  def index
    @page = Quarters::IndexPage.build
    follow(@page.indexes)
  end
end
