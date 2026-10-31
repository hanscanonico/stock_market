# frozen_string_literal: true

# The port: a price source answers fetch(symbol:, since:) with rows, or raises one of these. Adapters
# expose #fetch rather than the usual self.call because they are objects swapped behind this interface.
module PriceSources
  # Final: retrying can't conjure data for this symbol.
  class NoDataError < StandardError; end
  # Transient: AssetSyncJob retries it (ADR 0001).
  class FetchError < StandardError; end
end
