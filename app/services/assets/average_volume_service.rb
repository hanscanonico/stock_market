# frozen_string_literal: true

module Assets
  # The mean volume of a whole day over the last SESSIONS with trades, or nil for a newcomer.
  class AverageVolumeService
    include Callable
    include CachedRead

    SESSIONS = 50

    def initialize(asset:)
      @asset = asset
    end

    # An open page asks every 15 seconds.
    def call
      cache_read("average_volume", @asset.cache_fingerprint) do
        volumes = @asset.asset_values.where(volume: 1..).order(date: :desc).limit(SESSIONS).pluck(:volume)
        volumes.sum / SESSIONS if volumes.size == SESSIONS
      end
    end
  end
end
