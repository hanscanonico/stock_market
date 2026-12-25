# frozen_string_literal: true

class JanuaryEffectsController < ApplicationController
  include FollowsIndexes

  def index
    @page = JanuaryEffects::IndexPage.build
    follow(@page.indexes)
  end
end
