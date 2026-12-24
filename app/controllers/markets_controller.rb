# frozen_string_literal: true

class MarketsController < ApplicationController
  include QuoteRequests

  def index
    redirect_to market_path(Markets::YearPage.latest_year)
  end

  def show
    year = params[:year].to_i
    return redirect_to markets_path if Markets::YearPage.awaiting_first_session?(year)

    @page = Markets::YearPage.build(year: year)
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
