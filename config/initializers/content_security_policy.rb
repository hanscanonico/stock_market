# frozen_string_literal: true

# Define an application-wide content security policy.
# See the Securing Rails Applications Guide for more information:
# https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self, :https
    policy.font_src    :self, :https, :data
    policy.img_src     :self, :https, :data
    policy.object_src  :none
    policy.script_src  :self, :https
    # 'unsafe-inline' is intentionally retained for styles only: a number of
    # views set inline `style="..."` attributes (e.g. fixed input widths) and
    # the Turbo/Hotwire toolchain injects inline progress-bar styles. Scripts do
    # NOT use 'unsafe-inline' — they are nonce-gated below — so inline event
    # handlers and injected <script> tags remain blocked.
    policy.style_src   :self, :https, "'unsafe-inline'"
    policy.connect_src :self, :https, "wss:"
  end

  # Generate session nonces for permitted importmap and inline scripts.
  config.content_security_policy_nonce_generator = ->(request) { request.session.id.to_s }
  config.content_security_policy_nonce_directives = %w[script-src]

  # Report-only for now: violations are reported but NOT blocked, so we can
  # watch real production traffic before enforcing. The policy above has been
  # reviewed against the current views (no inline scripts/handlers; scripts are
  # nonce-gated), so flipping this to enforced should be safe — do it as its own
  # change once production violation reports confirm nothing legitimate trips it.
  config.content_security_policy_report_only = true
end
