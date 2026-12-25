# frozen_string_literal: true

class CurrencyReturnsController < ApplicationController
  include QuoteRequests

  def index
    @page = CurrencyReturns::Page.build(currency: params[:currency], period: params[:period])
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
