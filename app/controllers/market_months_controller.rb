# frozen_string_literal: true

class MarketMonthsController < ApplicationController
  include QuoteRequests

  def show
    month = Date.new(params[:market_year].to_i, params[:month].to_i)
    return redirect_to markets_path if Markets::MonthPage.awaiting_first_session?(month)

    @page = Markets::MonthPage.build(month: month)
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
