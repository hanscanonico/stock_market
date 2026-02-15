# frozen_string_literal: true

module Assets
  class DestroyService
    def self.call(asset)
      new(asset).call
    end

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
