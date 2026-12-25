# frozen_string_literal: true

class PresidentsController < ApplicationController
  include FollowsIndexes

  def index
    @page = Presidents::IndexPage.build
    follow(@page.indexes)
  end
end
