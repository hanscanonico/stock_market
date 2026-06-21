# frozen_string_literal: true

# Visibility into the read-path caches added for indicator datasets and currency
# conversions (see CachedRead). Logs HIT/MISS for our versioned keys so the cache
# win is observable locally. Kept at debug level: it's silent in production by
# default (where Sentry's cache instrumentation already records these spans) and
# verbose in development where debug logging is on.
ActiveSupport::Notifications.subscribe("cache_read.active_support") do |*args|
  event = ActiveSupport::Notifications::Event.new(*args)
  key = event.payload[:key].to_s
  next unless key.include?("#{CachedRead::CACHE_VERSION}/")

  Rails.logger.debug { "[read-cache] #{event.payload[:hit] ? 'HIT ' : 'MISS'} #{key}" }
end
