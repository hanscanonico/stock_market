# frozen_string_literal: true

class SuperBowlsController < ApplicationController
  include FollowsIndexes

  def index
    @page = SuperBowls::IndexPage.build
    follow(@page.indexes)
  end
end
