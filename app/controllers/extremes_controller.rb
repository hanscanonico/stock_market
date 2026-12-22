# frozen_string_literal: true

class ExtremesController < ApplicationController
  def index
    @page = Extremes::IndexPage.build
  end
end
