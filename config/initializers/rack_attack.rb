# frozen_string_literal: true

# Use Rails cache for rack-attack (defaults to Rails.cache)
Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new

module Rack
  class Attack
    # Throttle login attempts by IP
    throttle("logins/ip", limit: 20, period: 1.minute) do |req|
      req.ip if req.path == "/users/sign_in" && req.post?
    end

    # Throttle login attempts by email
    throttle("logins/email", limit: 10, period: 1.minute) do |req|
      req.params.dig("user", "email")&.downcase&.strip if req.path == "/users/sign_in" && req.post?
    end

    # Throttle password reset requests by IP
    throttle("password_resets/ip", limit: 5, period: 1.minute) do |req|
      req.ip if req.path == "/users/password" && req.post?
    end

    # Throttle simulation endpoint by IP
    throttle("simulations/ip", limit: 10, period: 1.minute) do |req|
      req.ip if req.path.start_with?("/simulation") && req.post?
    end

    # Return 429 with a Retry-After header
    self.throttled_responder = lambda do |request|
      match_data = request.env["rack.attack.match_data"]
      now = match_data[:epoch_time]
      retry_after = match_data[:period] - (now % match_data[:period])

      [
        429,
        { "Content-Type" => "text/plain", "Retry-After" => retry_after.to_s },
        ["Rate limit exceeded. Retry later.\n"]
      ]
    end
  end
end
