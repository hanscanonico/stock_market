# frozen_string_literal: true

class MarketQuartersController < ApplicationController
  include QuarterAddress
  include QuoteRequests

  def show
    quarter = quarter_from(params[:market_year], params[:quarter])
    return redirect_to markets_path if Markets::QuarterPage.awaiting_first_session?(quarter)

    @page = Markets::QuarterPage.build(quarter: quarter)
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
