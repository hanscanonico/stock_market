# frozen_string_literal: true

module Arena
  # The ready-made strategies compared on one asset, open to everyone.
  class AssetStrategiesController < ApplicationController
    def show
      @page = Arena::AssetStrategiesPage.build(asset: params.expect(:asset))
    end
  end
end
