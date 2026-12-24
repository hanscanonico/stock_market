# frozen_string_literal: true

class CurrentMarketsController < ApplicationController
  include QuoteRequests

  def index
    @page = CurrentMarkets::IndexPage.build
    ask_as_the_page_opens { ask_for_list(@page.list) }
  end
end
