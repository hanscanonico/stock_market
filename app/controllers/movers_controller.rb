# frozen_string_literal: true

class MoversController < ApplicationController
  include QuoteRequests

  def index
    @page = Movers::IndexPage.build
    ask_as_the_page_opens { ask_for_movers(@page.today) }
  end
end
