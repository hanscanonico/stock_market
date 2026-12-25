# frozen_string_literal: true

class ElectionsController < ApplicationController
  include FollowsIndexes

  def index
    @page = Elections::IndexPage.build
    follow(@page.indexes)
  end
end
