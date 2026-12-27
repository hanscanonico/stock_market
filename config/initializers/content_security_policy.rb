# frozen_string_literal: true

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self, :https
    policy.font_src    :self, :https, :data
    policy.img_src     :self, :https, :data
    policy.object_src  :none
    policy.base_uri    :none
    # Our own address, from which Cloudflare serves one too, then those of others by their path: their hosts also serve
    # the scripts of anybody (ADR 0038).
    policy.script_src  :self, "https://cdn.jsdelivr.net/npm/@sentry/", "https://cdn.jsdelivr.net/npm/@sentry-internal/",
                       "https://cdn.jsdelivr.net/npm/posthog-js@1/", "https://eu-assets.i.posthog.com/static/",
                       "https://www.googletagmanager.com/gtag/"
    # PostHog's session recording starts a worker from a blob.
    policy.worker_src  :self, :blob
    # Styles only: views use inline style attributes and Turbo injects its progress-bar styles.
    policy.style_src   :self, :https, "'unsafe-inline'"
    policy.connect_src :self, :https, "wss:"
  end

  # Not from the session, which has no id on a first visit: an empty nonce allows no script.
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
end
