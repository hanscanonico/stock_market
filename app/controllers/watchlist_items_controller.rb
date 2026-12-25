# frozen_string_literal: true

class WatchlistItemsController < ApplicationController
  before_action :authenticate_user!

  def create
    @asset = asset_named
    @watchlist_item = current_user.watchlist_items.watch(@asset)
    Funnel::ActivateService.call(user: current_user, via: "watchlist_item") if @watchlist_item.previously_new_record?

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back_or_to(instruments_path) }
    end
  end

  # The star of an outdated page has the id of an item since removed, and the symbol of its asset.
  def destroy
    items = current_user.watchlist_items
    @asset = items.find_by(id: params[:id])&.asset || asset_named
    items.where(asset: @asset).destroy_all

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back_or_to(instruments_path) }
    end
  end

  private

  def asset_named = Asset.find_by_symbol!(params[:symbol].to_s)
end
