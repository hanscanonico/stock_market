# frozen_string_literal: true

class Cac40StocksController < ApplicationController
  def index
    @page = Cac40Stocks::IndexPage.build(period: params[:period])
  end
end
