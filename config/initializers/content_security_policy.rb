# frozen_string_literal: true

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self, :https
    policy.font_src    :self, :https, :data
    policy.img_src     :self, :https, :data
    policy.object_src  :none
    policy.script_src  :self, :https
    # Styles only: views use inline style attributes and Turbo injects its progress-bar styles.
    # Scripts stay nonce-gated, so inline handlers and injected <script> tags are still blocked.
    policy.style_src   :self, :https, "'unsafe-inline'"
    policy.connect_src :self, :https, "wss:"
  end

  config.content_security_policy_nonce_generator = ->(request) { request.session.id.to_s }
  config.content_security_policy_nonce_directives = %w[script-src]

  # Report-only until production violation reports confirm nothing legitimate trips the policy;
  # enforce it as its own change.
  config.content_security_policy_report_only = true
end
