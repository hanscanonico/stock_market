# frozen_string_literal: true

class PerformersController < ApplicationController
  include QuoteRequests

  def index
    @page = Performers::IndexPage.build
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end

  def show
    year = params[:year].to_i
    return redirect_to performers_path if Performers::PeriodPage.unfinished_year?(year)

    @page = Performers::PeriodPage.for_year(year)
  end
end
