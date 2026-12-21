# frozen_string_literal: true

class MoversController < ApplicationController
  def index
    @page = Movers::IndexPage.build
  end
end
