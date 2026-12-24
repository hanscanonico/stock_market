# frozen_string_literal: true

class RecordHighsController < ApplicationController
  include FollowsIndexes

  def index
    @page = RecordHighs::IndexPage.build
    follow(@page.indexes)
  end
end
