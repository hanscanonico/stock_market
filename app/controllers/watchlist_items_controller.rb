# frozen_string_literal: true

class WatchlistItemsController < ApplicationController
  before_action :authenticate_user!

  def create
    asset = Assets::Base.find_by_symbol!(params[:symbol])
    @watchlist_item = current_user.watchlist_items.create!(
      asset_type: asset.class.name,
      asset_id: asset.id
    )
    @asset = asset

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back(fallback_location: instruments_path) }
    end
  end

  def destroy
    @watchlist_item = current_user.watchlist_items.find(params[:id])
    authorize! :destroy, @watchlist_item
    @asset = @watchlist_item.asset
    @watchlist_item.destroy!

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back(fallback_location: instruments_path) }
    end
  end
end
