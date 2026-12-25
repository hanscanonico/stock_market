# frozen_string_literal: true

module Assets
  # The mean volume of a whole day over the last SESSIONS with trades +before+ a day, or nil for a newcomer.
  class AverageVolumeService
    include Callable
    include CachedRead

    SESSIONS = 50

    def initialize(asset:, before:)
      @asset = asset
      @before = before
    end

    # An open page asks every 15 seconds.
    def call
      cache_read("average_volume", @asset.cache_fingerprint, @before) do
        traded = @asset.asset_values.where(date: ...@before, volume: 1..)
        volumes = traded.order(date: :desc).limit(SESSIONS).pluck(:volume)
        volumes.sum / SESSIONS if volumes.size == SESSIONS
      end
    end
  end
end
