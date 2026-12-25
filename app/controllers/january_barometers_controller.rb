# frozen_string_literal: true

class JanuaryBarometersController < ApplicationController
  include FollowsIndexes

  def index
    @page = JanuaryBarometers::IndexPage.build
    follow(@page.indexes)
  end
end
