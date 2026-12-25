# frozen_string_literal: true

class PresidentialCyclesController < ApplicationController
  include FollowsIndexes

  def index
    @page = PresidentialCycles::IndexPage.build
    follow(@page.indexes)
  end
end
