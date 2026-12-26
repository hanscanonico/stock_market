# frozen_string_literal: true

module Watchlists
  class AddService
    include Callable

    def initialize(user:, asset:)
      @user = user
      @asset = asset
    end

    def call
      item = @user.watchlist_items.watch(@asset)
      Funnel::ActivateService.call(user: @user, via: "watchlist_item") if item.previously_new_record?
      item
    end
  end
end
