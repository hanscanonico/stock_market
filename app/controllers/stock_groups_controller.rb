# frozen_string_literal: true

class StockGroupsController < ApplicationController
  include QuoteRequests

  def index
    @page = StockGroups::IndexPage.build(period: params[:period])
  end

  def show
    group = StockGroup.find(params.expect(:slug))
    @page = StockGroups::ShowPage.build(stock_group: group, period: params[:period])
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
