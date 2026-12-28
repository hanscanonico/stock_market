# frozen_string_literal: true

class WatchlistItemsController < ApplicationController
  before_action :authenticate_user!

  def create
    @asset = asset_named
    @watchlist_item = Watchlists::AddService.call(user: current_user, asset: @asset)
    @page = Watchlists::ShowPage.build(user: current_user) if params[:origin] == "watchlist"

    respond_to do |format|
      format.turbo_stream { render "watchlists/added" if @page }
      format.html { redirect_back_or_to(instruments_path) }
    end
  end

  # The star of an outdated page has the id of an item since removed, and the symbol of its asset.
  def destroy
    @asset = current_user.watchlist_items.find_by(id: params[:id])&.asset || asset_named
    Watchlists::RemoveService.call(user: current_user, asset: @asset)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back_or_to(instruments_path) }
    end
  end

  private

  def asset_named = Asset.find_by_symbol!(params[:symbol].to_s)
end
