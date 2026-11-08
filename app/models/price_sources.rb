# frozen_string_literal: true

# The port: fetch(symbol:, since:) answers rows or raises one of these, and name_for(symbol) names the
# source that serves the symbol. Adapters are objects swapped behind it, hence #fetch, not self.call.
module PriceSources
  # Final: retrying can't conjure data for this symbol.
  class NoDataError < StandardError; end
  # Transient: AssetSyncJob retries it (ADR 0001).
  class FetchError < StandardError; end
end
