# frozen_string_literal: true

Rails.application.configure do
  config.content_security_policy do |policy|
    # https://developers.google.com/tag-platform/security/guides/csp, without the hosts of its advertising.
    google = ["https://www.googletagmanager.com", "https://*.google-analytics.com"]

    policy.default_src :self
    policy.object_src  :none
    policy.base_uri    :none
    # Our own address, from which Cloudflare serves one too, then Google's by its path: its host also serves the scripts
    # of anybody (ADR 0038).
    policy.script_src  :self, "https://www.googletagmanager.com/gtag/"
    # PostHog's session recording starts a worker from a blob.
    policy.worker_src  :self, :blob
    # Views use inline style attributes and Turbo injects its progress-bar styles.
    policy.style_src   :self, "'unsafe-inline'"
    policy.img_src     :self, :data, *google
    # Our websocket by its address: Safari long left it out of 'self'.
    policy.connect_src :self, "wss://vantage-ledger.com", *google, "https://*.analytics.google.com",
                       -> { PosthogSettings.browser_hosts }, -> { SentrySettings.browser_host }
  end

  # Not from the session, which has no id on a first visit: an empty nonce allows no script.
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
end
