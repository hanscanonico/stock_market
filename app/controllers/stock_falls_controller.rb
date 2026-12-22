# frozen_string_literal: true

class StockFallsController < ApplicationController
  def index
    @page = StockFalls::IndexPage.build
  end
end
