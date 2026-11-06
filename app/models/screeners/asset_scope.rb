# frozen_string_literal: true

module Screeners
  # Shared by Screeners::IndexPage and the nightly saved-screener run so one fingerprint always
  # describes one scan.
  module AssetScope
    # A retired symbol's frozen bars would otherwise match the same screens forever.
    STALE_AFTER_DAYS = 10

    def self.for(category)
      scope = Asset.where(asset_values_count: 2.., current_price_date: (Date.current - STALE_AFTER_DAYS)..)
      scope = scope.by_type(category) unless category == "all"
      scope
    end
  end
end
