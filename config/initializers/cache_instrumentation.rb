# frozen_string_literal: true

# Logs HIT/MISS for CachedRead keys at debug level: silent in production, where Sentry already
# records cache spans.
ActiveSupport::Notifications.subscribe("cache_read.active_support") do |*args|
  event = ActiveSupport::Notifications::Event.new(*args)
  key = event.payload[:key].to_s
  next unless key.include?("#{CachedRead::CACHE_VERSION}/")

  Rails.logger.debug { "[read-cache] #{event.payload[:hit] ? 'HIT ' : 'MISS'} #{key}" }
end
