# frozen_string_literal: true

module Watchlists
  class RemoveService
    include Callable

    def initialize(user:, asset:)
      @user = user
      @asset = asset
    end

    def call = @user.watchlist_items.where(asset: @asset).destroy_all
  end
end
