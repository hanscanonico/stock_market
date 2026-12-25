# frozen_string_literal: true

class WatchlistsController < ApplicationController
  include QuoteRequests

  before_action :authenticate_user!

  def show
    @watchlist_items = current_user.watchlist_items.includes(:asset)
    @list = LiveQuotes::PriceList.new(@watchlist_items.map(&:asset), drawn: true, yearly: true)
    ask_as_the_page_opens { ask_for_list(@list) }
  end
end
