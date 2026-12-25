# frozen_string_literal: true

class CurrencyYearsController < ApplicationController
  include QuoteRequests

  def index
    @page = CurrencyYears::Page.build(currency: params.expect(:currency))
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
