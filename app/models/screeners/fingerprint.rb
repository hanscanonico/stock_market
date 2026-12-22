# frozen_string_literal: true

module Screeners
  # Shared by the Screeners::IndexPage results cache and the nightly run, which groups identical
  # screens across users. A watchlist is one user's, so its screens never leave that user.
  module Fingerprint
    def self.for(condition:, category:, user: nil)
      owner = [user&.id] if category == AssetScope::WATCHLIST
      Digest::SHA256.hexdigest(
        [condition.indicator_kind, condition.period, condition.params,
         condition.output, condition.comparator, condition.threshold,
         condition.compare_kind, condition.compare_period, condition.compare_output,
         category, *owner].to_json
      )
    end
  end
end
