# frozen_string_literal: true

class WatchlistsController < ApplicationController
  include WatchlistPreloading

  before_action :authenticate_user!

  def show
    @watchlist_items = current_user.watchlist_items.includes(:asset)
    load_watched_items
  end
end
