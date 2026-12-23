# frozen_string_literal: true

class JanuaryEffectsController < ApplicationController
  def index
    @page = JanuaryEffects::IndexPage.build
  end
end
