# frozen_string_literal: true

module Screeners
  # Canonical asset universe of a screener scan: assets with enough history
  # to compute indicators, optionally narrowed to a category. Shared by the
  # interactive screener (Screeners::IndexPage) and the nightly saved-screener
  # run so the same fingerprint always describes the same scan.
  module AssetScope
    def self.for(category)
      scope = Asset.where(asset_values_count: 2..)
      scope = scope.by_type(category) unless category == "all"
      scope
    end
  end
end
