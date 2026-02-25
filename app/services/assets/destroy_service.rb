# frozen_string_literal: true

module Assets
  class DestroyService
    include Callable

    def initialize(asset)
      @asset = asset
    end

    def call
      @asset.destroy!
      true
    rescue ActiveRecord::RecordNotDestroyed
      false
    end
  end
end
