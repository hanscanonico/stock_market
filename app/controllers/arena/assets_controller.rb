# frozen_string_literal: true

module Arena
  # What a strategy may trade, for the asset picker of its form.
  class AssetsController < ApplicationController
    def index
      assets = UniverseService.assets.in_name_order
      render json: helpers.arena_asset_options(assets).map { |text, value| { value: value, text: text } }
    end
  end
end
