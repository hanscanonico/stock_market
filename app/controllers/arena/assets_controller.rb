# frozen_string_literal: true

module Arena
  # What a strategy may trade, for the asset picker of its form.
  class AssetsController < ApplicationController
    def index
      render json: helpers.asset_picker_json(UniverseService.assets.in_search_order)
    end
  end
end
