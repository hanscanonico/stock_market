# frozen_string_literal: true

module Screeners
  # Canonical identity of a screener scan: same condition + category ⇒ same
  # fingerprint. Shared by the results cache (Screeners::IndexPage) and the
  # nightly saved-screener run, which groups identical screens across users
  # so each distinct scan is computed once.
  module Fingerprint
    def self.for(condition:, category:)
      Digest::SHA256.hexdigest(
        [condition.indicator_kind, condition.period, condition.params,
         condition.output, condition.comparator, condition.threshold,
         condition.compare_kind, condition.compare_period, condition.compare_output,
         category].to_json
      )
    end
  end
end
