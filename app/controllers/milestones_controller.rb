# frozen_string_literal: true

class MilestonesController < ApplicationController
  def index
    @page = Milestones::IndexPage.build
  end
end
