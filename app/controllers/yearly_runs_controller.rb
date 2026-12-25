# frozen_string_literal: true

class YearlyRunsController < ApplicationController
  include QuoteRequests

  def index
    @page = YearlyRuns::IndexPage.build
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
