# frozen_string_literal: true

module Arena
  # The ready-made strategies compared on one asset, open to everyone.
  class AssetStrategiesController < ApplicationController
    include QuoteRequests

    def show
      @page = Arena::AssetStrategiesPage.build(asset: params.expect(:asset))
      ask_as_the_page_opens { ask_for_list(@page.now) }
    end
  end
end
