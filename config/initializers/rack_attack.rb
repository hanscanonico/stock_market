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

      def changes_a_contest?
        !get? && !head? && page_path.start_with?("/contest/") && !page_path.end_with?("/join", "/again")
      end

      # A short digest of the token the address holds, never the token itself.
      def link = Digest::SHA256.hexdigest(params["token"].to_s).first(16)

      # One IPv6 subscriber holds a whole /64, and can change address within it at will.
      def network
        address = IPAddr.new(ip)
        address.ipv6? ? address.mask(64).to_s : ip
      rescue IPAddr::InvalidAddressError
        ip
      end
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

    # Each one can email an address without an account (ADR 0047).
    throttle("cross_emails/ip", limit: 5, period: 1.hour) do |req|
      req.network if req.posts_to?("/cross-emails")
    end

    # Each one is kept for months.
    throttle("assistant_registrations/ip", limit: 20, period: 1.hour) do |req|
      req.ip if req.posts_to?("/oauth/register")
    end

    # Each one can fetch the document that describes an assistant.
    throttle("assistant_sign_ins/ip", limit: 30, period: 1.minute) do |req|
      req.ip if req.reads?("/oauth/authorize") || req.posts_to?("/oauth/authorize")
    end

    throttle("consent_choices/ip", limit: 10, period: 1.minute) do |req|
      req.ip if req.posts_to?("/consent_choices")
    end

    # Each one sends a first notification.
    throttle("push_subscriptions/ip", limit: 10, period: 1.hour) do |req|
      req.ip if req.posts_to?("/push_subscription")
    end

    # Server-side backstop to the client-controlled cookie limit, for what Investments::SimulationPage#asked? tells.
    throttle("simulations/ip", limit: 10, period: 1.minute) do |req|
      req.ip if req.reads?("/investment_simulations") &&
                Investments::SimulationPage::PARAMS.any? { |param| req.params.key?(param.to_s) }
    end

    # A year of an indicator is worked out for each period typed.
    throttle("alert_previews/ip", limit: 120, period: 1.minute) do |req|
      req.ip if req.reads?("/indicator_alerts/preview")
    end

    # A visitor's own pair is worked out from every month of the asset's closes, uncached.
    throttle("own_pairs/ip", limit: 30, period: 1.minute) do |req|
      if req.reads?("/then-and-now") && ThenAndNow::Question::PARAMS.any? { |param| req.params.key?(param.to_s) }
        req.network
      end
    end

    # Each one sends a confirmation.
    throttle("letters/ip", limit: 5, period: 1.hour) do |req|
      req.network if req.posts_to?("/letter-to-yourself")
    end

    # Each one is kept until 90 days after its end (ADR 0069).
    throttle("contests/ip", limit: 5, period: 1.hour) do |req|
      req.network if req.posts_to?("/stock-picking-contest") || req.posts_to?("/contest/again")
    end

    # However many links a connection holds. Checked first, so that past it a made-up token adds no counter.
    throttle("contest_all/ip", limit: 1_000, period: 1.hour) do |req|
      req.network if req.changes_a_contest? || req.posts_to?("/contest/join")
    end

    # A class on one connection joins from it, each on their own phone: joins and changes count by link as well.
    throttle("contest_joins/ip", limit: 120, period: 1.hour) do |req|
      "#{req.network}:#{req.link}" if req.posts_to?("/contest/join")
    end

    # The forms' PATCH and DELETE arrive as such: Rack::MethodOverride runs first.
    throttle("contest_changes/ip", limit: 120, period: 1.hour) do |req|
      "#{req.network}:#{req.link}" if req.changes_a_contest?
    end

    self.throttled_responder = lambda do |request|
      period, now = request.env["rack.attack.match_data"].values_at(:period, :epoch_time)
      request.env[ErrorPages::WAIT] = period - (now % period)
      raise ActionController::TooManyRequests
    end
  end
end
