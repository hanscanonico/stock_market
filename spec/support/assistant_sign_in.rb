# frozen_string_literal: true

# Signs in to /mcp as an AI assistant does: registration, consent of the user, then a code changed for tokens.
module AssistantSignIn
  SITE = "http://example.com"
  VERIFIER = "a-verifier-long-enough-for-the-43-characters-of-pkce"
  CHALLENGE = Base64.urlsafe_encode64(Digest::SHA256.digest(VERIFIER), padding: false)
  CALLBACK = "https://assistant.example/callback"

  def register_assistant(name: "Helper", redirect_uris: [CALLBACK])
    post "/oauth/register", params: { client_name: name, redirect_uris: redirect_uris }.to_json,
                            headers: { "Content-Type" => "application/json" }
    response.parsed_body
  end

  def sign_in_request(client_id, **changes)
    { client_id: client_id, redirect_uri: CALLBACK, response_type: "code", state: "abc", scope: "assistant",
      code_challenge: CHALLENGE, code_challenge_method: "S256", resource: "#{SITE}/mcp", **changes }.compact
  end

  def redirect_params = Rack::Utils.parse_query(URI(response.location).query)

  def approved_code(client_id, **)
    post "/oauth/authorize", params: sign_in_request(client_id, **)
    redirect_params.fetch("code")
  end

  def exchange(client_id, **params)
    post "/oauth/token", params: { client_id: client_id, **params }
    response.parsed_body
  end

  def tokens_for_code(client_id, code, **changes)
    exchange(client_id, grant_type: "authorization_code", code: code, redirect_uri: CALLBACK, code_verifier: VERIFIER, **changes)
  end

  # For a user already signed in to the site.
  def connect_assistant(**)
    client_id = register_assistant(**).fetch("client_id")
    { client_id: client_id, **tokens_for_code(client_id, approved_code(client_id)).symbolize_keys }
  end
end

RSpec.configure do |config|
  config.include AssistantSignIn, :assistant_sign_in
  config.before(:each, :assistant_sign_in, type: :request) { host! "example.com" }
end
