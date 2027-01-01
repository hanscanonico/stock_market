# frozen_string_literal: true

class WarsAndAttacksController < ApplicationController
  def index
    @page = WarsAndAttacks::IndexPage.build
  end
end
