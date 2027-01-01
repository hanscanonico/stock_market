# frozen_string_literal: true

module Arena
  # What a strategy may trade, or with +watched+ what its rules may read, for the asset pickers of its form.
  class AssetsController < ApplicationController
    def index
      expires_in 1.hour
      assets = params[:watched].present? ? Asset.watchable : UniverseService.assets
      render json: helpers.asset_picker_json(assets.in_search_order)
    end
  end
end
