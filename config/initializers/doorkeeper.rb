# frozen_string_literal: true

# The sign-in of AI assistants (ADR 0035). OAUTH_ISSUER is for a development server on another port than 3000.
site = ENV.fetch("OAUTH_ISSUER") do
  ActionDispatch::Http::URL.full_url_for(Rails.application.config.action_mailer.default_url_options)
end
mcp_address = Rails.application.config.x.mcp_address = "#{site}/mcp"

# An assistant's site can take ten seconds to give the document that describes it, and the web server has three threads.
module OneClientDocumentAtATime
  TURN = Concurrent::Semaphore.new(1)

  def fetch(client_id) = TURN.try_acquire(1) { super }
end
Doorkeeper::OAuth::ClientIdMetadataDocument.singleton_class.prepend(OneClientDocumentAtATime)

Doorkeeper.configure do
  orm :active_record
  base_controller "ApplicationController"
  resource_owner_authenticator { current_user || warden.authenticate!(scope: :user) }

  issuer site
  custom_metadata registration_endpoint: "#{site}/oauth/register"
  # A token asked for another address is refused: another server could be asking for it, to use it here.
  resource_indicator_validator ->(resources, _client) { resources == [mcp_address] }
  require_resource_indicator true
  handle_auth_errors :redirect

  default_scopes :assistant
  enforce_configured_scopes
  grant_flows %w[authorization_code]
  force_pkce
  pkce_code_challenge_methods %w[S256]
  client_authentication %i[none]
  use_client_id_metadata_documents scopes: %w[assistant]
  allow_token_introspection false

  access_token_expires_in 1.hour
  use_refresh_token
  hash_token_secrets

  force_ssl_in_redirect_uri true
  allow_http_loopback_redirect_uris true
end
