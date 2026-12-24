# frozen_string_literal: true

class Cac40StocksController < ApplicationController
  include QuoteRequests

  def index
    @page = Cac40Stocks::IndexPage.build(period: params[:period])
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
