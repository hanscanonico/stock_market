# frozen_string_literal: true

class LargestEtfsController < ApplicationController
  include QuoteRequests

  def index
    @page = LargestEtfs::IndexPage.build(period: params[:period])
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
