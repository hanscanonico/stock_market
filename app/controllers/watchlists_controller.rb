# frozen_string_literal: true

class WatchlistsController < ApplicationController
  include QuoteRequests

  before_action :authenticate_user!

  def show
    @page = Watchlists::ShowPage.build(user: current_user)
    ask_as_the_page_opens { ask_for_list(@page.list) }
  end
end
