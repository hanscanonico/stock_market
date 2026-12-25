# frozen_string_literal: true

# Rails.cache (solid_cache in production) shares counters across Puma workers; a per-process
# MemoryStore would multiply every limit by the worker count.
Rack::Attack.cache.store = Rails.cache

module Rack
  class Attack
    class Request
      # Routes accept (/:locale) and (.:format), so one page answers at several paths.
      def page_path
        LocalizedPath.for(path, I18n.default_locale).sub(%r{\.[^/.]+\z}, "")
      end

      # Rails answers HEAD by running the GET action.
      def reads?(page) = (get? || head?) && page_path == page

      def posts_to?(page) = post? && page_path == page
    end

    throttle("logins/ip", limit: 20, period: 1.minute) do |req|
      req.ip if req.posts_to?("/users/sign_in")
    end

    throttle("logins/email", limit: 10, period: 1.minute) do |req|
      req.params.dig("user", "email")&.downcase&.strip if req.posts_to?("/users/sign_in")
    end

    throttle("signups/ip", limit: 5, period: 1.hour) do |req|
      req.ip if req.posts_to?("/users")
    end

    throttle("account_emails/ip", limit: 5, period: 1.minute) do |req|
      req.ip if %w[/users/password /users/confirmation /users/unlock].any? { |page| req.posts_to?(page) }
    end

    throttle("consent_choices/ip", limit: 10, period: 1.minute) do |req|
      req.ip if req.posts_to?("/consent_choices")
    end

    # Each one sends a first notification.
    throttle("push_subscriptions/ip", limit: 10, period: 1.hour) do |req|
      req.ip if req.posts_to?("/push_subscription")
    end

    # Server-side backstop to the client-controlled cookie limit; the params mirror
    # Investments::SimulationPage#performing_simulation?.
    throttle("simulations/ip", limit: 10, period: 1.minute) do |req|
      if req.reads?("/investment_simulations") &&
         req.params.values_at("asset_symbol", "amount", "start_date").all?(&:present?)
        req.ip
      end
    end

    # A year of an indicator is worked out for each period typed.
    throttle("alert_previews/ip", limit: 120, period: 1.minute) do |req|
      req.ip if req.reads?("/indicator_alerts/preview")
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
