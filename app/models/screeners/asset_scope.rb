# frozen_string_literal: true

module Screeners
  # Shared by Screeners::IndexPage and the nightly saved-screener run so one fingerprint always
  # describes one scan.
  module AssetScope
    # recently_priced: a retired symbol's frozen bars would otherwise match the same screens forever.
    def self.for(category)
      scope = Asset.recently_priced.where(asset_values_count: 2..)
      scope = scope.by_type(category) unless category == "all"
      scope
    end
  end
end
