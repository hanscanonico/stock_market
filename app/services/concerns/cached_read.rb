# frozen_string_literal: true

# Read-through caching for expensive, deterministic read paths whose inputs only
# change when an asset is re-synced (daily). Keys embed a freshness fingerprint
# (Asset#cache_fingerprint) so entries self-invalidate when the underlying data
# changes — no manual busting. A version prefix lets us bust everything at once,
# and a TTL backstops any freshness drift (e.g. an FX series updating without the
# main asset's fingerprint moving).
#
# Bump CACHE_VERSION whenever a cached value's *meaning* changes — not only when
# its shape changes. Logic fixes that alter computed numbers (e.g. correcting an
# indicator formula) leave the shape intact but make every cached entry wrong, so
# they must bump the version too; otherwise stale results are served until the TTL
# expires.
module CachedRead
  CACHE_VERSION = "v1"
  DEFAULT_TTL = 25.hours

  private

  # Cache the block's result under a key built from +namespace+, the asset
  # +fingerprint+, and any +discriminators+ that affect the output. When
  # +fingerprint+ is blank the block runs uncached, so we never store data that
  # lacks a reliable invalidation signal.
  def cache_read(namespace, fingerprint, *discriminators, expires_in: DEFAULT_TTL, skip_store_if: nil, &block)
    return block.call if fingerprint.blank?

    key = cache_read_key(namespace, fingerprint, discriminators)
    return Rails.cache.fetch(key, expires_in: expires_in, &block) if skip_store_if.nil?

    fetch_unless_degenerate(key, skip_store_if, expires_in: expires_in, &block)
  end

  # Like Rails.cache.fetch, but a computed value the predicate flags as
  # degenerate is returned without being stored (e.g. a converter handing back
  # its raw input when no FX data exists — caching it would pin the unconverted
  # series for a full TTL).
  def fetch_unless_degenerate(key, degenerate, expires_in:, &block)
    cached = Rails.cache.read(key)
    return cached unless cached.nil?

    block.call.tap do |value|
      Rails.cache.write(key, value, expires_in: expires_in) unless degenerate.call(value)
    end
  end

  def cache_read_key(namespace, fingerprint, discriminators)
    digest = Digest::SHA256.hexdigest(discriminators.map(&:inspect).join("|"))
    "#{CACHE_VERSION}/#{namespace}/#{fingerprint}/#{digest}"
  end
end
