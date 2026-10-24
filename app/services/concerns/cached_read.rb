# frozen_string_literal: true

# Keys embed Asset#cache_fingerprint so entries self-invalidate; the TTL backstops drift such as an FX
# series moving without the asset's fingerprint.
module CachedRead
  # Bump when a cached value's meaning changes, not only its shape (e.g. a corrected indicator formula).
  CACHE_VERSION = "v1"
  DEFAULT_TTL = 25.hours

  private

  # A blank +fingerprint+ runs the block uncached: we never store data that lacks
  # a reliable invalidation signal.
  def cache_read(namespace, fingerprint, *discriminators, expires_in: DEFAULT_TTL, skip_store_if: nil, &block)
    return block.call if fingerprint.blank?

    key = cache_read_key(namespace, fingerprint, discriminators)
    return Rails.cache.fetch(key, expires_in: expires_in, &block) if skip_store_if.nil?

    fetch_unless_degenerate(key, skip_store_if, expires_in: expires_in, &block)
  end

  # Like Rails.cache.fetch, but a value the predicate flags as degenerate is returned unstored.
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
