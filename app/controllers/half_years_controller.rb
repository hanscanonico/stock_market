# frozen_string_literal: true

class HalfYearsController < ApplicationController
  include FollowsIndexes

  def index
    @page = HalfYears::IndexPage.build
    follow(@page.indexes)
  end
end
