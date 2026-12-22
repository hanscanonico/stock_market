# frozen_string_literal: true

class WatchlistsController < ApplicationController
  before_action :authenticate_user!

  def show
    @watchlist_items = current_user.watchlist_items.includes(:asset)
  end
end
