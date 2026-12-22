# frozen_string_literal: true

# Rails.cache (solid_cache in production) shares counters across Puma workers; a per-process
# MemoryStore would multiply every limit by the worker count.
Rack::Attack.cache.store = Rails.cache

module Rack
  class Attack
    throttle("logins/ip", limit: 20, period: 1.minute) do |req|
      req.ip if req.path == "/users/sign_in" && req.post?
    end

    throttle("logins/email", limit: 10, period: 1.minute) do |req|
      req.params.dig("user", "email")&.downcase&.strip if req.path == "/users/sign_in" && req.post?
    end

    throttle("signups/ip", limit: 5, period: 1.hour) do |req|
      req.ip if req.path == "/users" && req.post?
    end

    throttle("password_resets/ip", limit: 5, period: 1.minute) do |req|
      req.ip if req.path == "/users/password" && req.post?
    end

    throttle("consent_choices/ip", limit: 10, period: 1.minute) do |req|
      req.ip if req.path == "/consent_choices" && req.post?
    end

    # Server-side backstop to the client-controlled cookie limit; the params mirror
    # Investments::SimulationPage#performing_simulation?.
    throttle("simulations/ip", limit: 10, period: 1.minute) do |req|
      if req.get? && LocalizedPath.for(req.path, I18n.default_locale) == "/investment_simulations" &&
         req.params.values_at("asset_symbol", "amount", "start_date").all?(&:present?)
        req.ip
      end
    end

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
