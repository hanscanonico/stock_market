# frozen_string_literal: true

class CorrectionsController < ApplicationController
  include FollowsIndexes

  def index
    @page = Corrections::IndexPage.build
    follow(@page.indexes)
  end
end
