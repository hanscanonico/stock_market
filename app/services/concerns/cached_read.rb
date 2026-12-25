# frozen_string_literal: true

# Keys embed Asset#cache_fingerprint so entries self-invalidate; the TTL backstops drift such as an FX
# series moving without the asset's fingerprint.
module CachedRead
  # Bump when a cached value's meaning changes, not only its shape (e.g. a corrected indicator formula).
  CACHE_VERSION = "v8"
  DEFAULT_TTL = 25.hours

  private

  # A blank +fingerprint+ runs the block uncached: we never store data that lacks
  # a reliable invalidation signal. A nil is not stored either.
  def cache_read(namespace, fingerprint, *discriminators, expires_in: DEFAULT_TTL, skip_store_if: nil, &)
    return yield if fingerprint.blank?

    key = cache_read_key(namespace, fingerprint, discriminators)
    cached = read_entry(key)
    return cached unless cached.nil?

    yield.tap do |value|
      Rails.cache.write(key, value, expires_in: expires_in) unless value.nil? || skip_store_if&.call(value)
    end
  end

  # Moves when any of the assets is synced. nil, so nothing is stored, while one of them never was.
  def shared_fingerprint(assets)
    prints = assets.map(&:cache_fingerprint)
    Digest::SHA256.hexdigest(prints.sort.join("+")) if prints.any? && prints.all?
  end

  # Rails lets through what Marshal raises on a Data whose members changed since (TypeError) or whose class is gone.
  def read_entry(key)
    Rails.cache.read(key)
  rescue TypeError, ArgumentError
    nil
  end

  def cache_read_key(namespace, fingerprint, discriminators)
    digest = Digest::SHA256.hexdigest(discriminators.map(&:inspect).join("|"))
    "#{CACHE_VERSION}/#{namespace}/#{fingerprint}/#{digest}"
  end
end
