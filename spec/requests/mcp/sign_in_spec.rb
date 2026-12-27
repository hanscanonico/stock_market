# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sign-in of an AI assistant", :assistant_sign_in do
  include ActiveSupport::Testing::TimeHelpers

  let(:site) { AssistantSignIn::SITE }
  let(:user) { create(:user) }

  def main = response.parsed_body.at_css("main")

  it "tells an assistant without a token where to sign in", :aggregate_failures do
    mcp_request("tools/list")
    address = response.headers["WWW-Authenticate"][/resource_metadata="([^"]+)"/, 1]
    expect(address).to eq("#{site}/.well-known/oauth-protected-resource/mcp")

    get address
    expect(response.parsed_body).to include("resource" => "#{site}/mcp", "authorization_servers" => [site])

    get "#{site}/.well-known/oauth-authorization-server"
    expect(response.parsed_body).to include(
      "issuer" => site, "authorization_endpoint" => "#{site}/oauth/authorize", "token_endpoint" => "#{site}/oauth/token",
      "registration_endpoint" => "#{site}/oauth/register", "code_challenge_methods_supported" => ["S256"],
      "token_endpoint_auth_methods_supported" => ["none"], "client_id_metadata_document_supported" => true,
      "authorization_response_iss_parameter_supported" => true, "grant_types_supported" => %w[authorization_code refresh_token]
    )
  end

  it "asks for a sign-in first, then comes back to the question", :aggregate_failures do
    question = "/oauth/authorize?#{sign_in_request(register_assistant['client_id']).to_query}"
    get question
    expect(response).to redirect_to("#{site}/users/sign_in")

    post user_session_path, params: { user: { email: user.email, password: user.password } }
    expect(response).to redirect_to(question)
    follow_redirect!
    expect(main.text).to include("Connect an unverified app?", user.email, "assistant.example")
  end

  context "with a signed-in user" do
    before { sign_in user }

    it "lets an approved assistant act for them, and no one else", :aggregate_failures do
      client_id = register_assistant["client_id"]
      code = approved_code(client_id)
      expect(redirect_params).to include("state" => "abc", "iss" => site)

      token = tokens_for_code(client_id, code).fetch("access_token")
      create(:watchlist_item, user: user, asset: create(:stock, symbol: "AAPL"))
      create(:watchlist_item, user: create(:user), asset: create(:stock, symbol: "MSFT"))
      watchlist = answer_to("get_watchlist", token: token).to_s
      expect(watchlist).to include("AAPL")
      expect(watchlist).not_to include("MSFT")
    end

    it "sends the code by a form to an assistant that asks for one", :aggregate_failures do
      client_id = register_assistant["client_id"]
      post "/oauth/authorize", params: sign_in_request(client_id, response_mode: "form_post")
      form = main.at_css("form")
      answer = form.css("input[type=hidden]").to_h { |field| [field["name"], field["value"]] }

      expect(form.to_h).to include("action" => AssistantSignIn::CALLBACK, "method" => "post")
      expect(answer.keys).to contain_exactly("code", "state", "iss")
      expect(response.headers["Content-Security-Policy"]).to include("'nonce-#{main.at_css('script')['nonce']}'")
      expect(tokens_for_code(client_id, answer["code"])).to include("access_token")
    end

    it "gives a refused assistant no code", :aggregate_failures do
      delete "/oauth/authorize", params: sign_in_request(register_assistant["client_id"])

      expect(response.location).to start_with("https://assistant.example/callback?")
      expect(redirect_params).to include("error" => "access_denied")
      expect(redirect_params).not_to include("code")
    end

    it "always asks, also an assistant connected before" do
      client_id = connect_assistant[:client_id]
      get "/oauth/authorize", params: sign_in_request(client_id)

      expect(main.text).to include("Connect an unverified app?")
    end

    it "changes a refresh token for new tokens, once they are used the old ones stop", :aggregate_failures do
      first = connect_assistant
      second = exchange(first[:client_id], grant_type: "refresh_token", refresh_token: first[:refresh_token])
      mcp_request("tools/list", token: second["access_token"])
      expect(response).to have_http_status(:ok)

      mcp_request("tools/list", token: first[:access_token])
      expect(response).to have_http_status(:unauthorized)
      expect(exchange(first[:client_id], grant_type: "refresh_token", refresh_token: first[:refresh_token])).to include("error" => "invalid_grant")
    end

    it "takes a token that happens to start like an access token of ours" do
      allow(Doorkeeper::OAuth::Helpers::UniqueToken).to receive(:generate) { "vl_#{SecureRandom.hex}" }

      expect(call_tool("get_watchlist", token: connect_assistant.fetch(:access_token))["isError"]).to be(false)
    end

    it "stops a token after an hour" do
      token = connect_assistant[:access_token]
      travel_to(61.minutes.from_now) { mcp_request("tools/list", token: token) }

      expect(response.headers["WWW-Authenticate"]).to include('error="invalid_token"')
    end

    it "wants proof that the code comes back to who asked for it" do
      client_id = register_assistant["client_id"]

      expect(tokens_for_code(client_id, approved_code(client_id), code_verifier: "another")).to include("error" => "invalid_grant")
    end

    it "refuses a request without PKCE, for another server, or that names none", :aggregate_failures do
      client_id = register_assistant["client_id"]
      [[:post, { code_challenge: nil }, "invalid_request"], [:get, { code_challenge: nil }, "invalid_request"],
       [:post, { resource: "https://elsewhere.example/mcp" }, "invalid_target"], [:get, { resource: nil }, "invalid_target"]].each do |verb, change, error|
        public_send(verb, "/oauth/authorize", params: sign_in_request(client_id, **change))
        expect(redirect_params).to include("error" => error, "iss" => site)
        expect(redirect_params).not_to include("code")
      end
    end

    it "sends nothing to an address that the assistant didn't register", :aggregate_failures do
      client_id = register_assistant["client_id"]
      %i[get post delete].each do |verb|
        public_send(verb, "/oauth/authorize", params: sign_in_request(client_id, redirect_uri: "https://elsewhere.example/"))
        expect(response).not_to be_redirect
      end
      expect(main.text).to include("This assistant can't connect")
    end

    it "accepts any port of the user's own device" do
      client_id = register_assistant(redirect_uris: ["http://127.0.0.1/callback"])["client_id"]
      get "/oauth/authorize", params: sign_in_request(client_id, redirect_uri: "http://127.0.0.1:43117/callback")

      expect(main.text).to include("an app on this device (127.0.0.1)")
    end
  end

  context "with an assistant that publishes who it is" do
    let(:client_id) { "https://claude.ai/oauth/metadata" }
    let(:document) { { client_id: client_id, client_name: "Claude", redirect_uris: [AssistantSignIn::CALLBACK] } }

    before do
      sign_in user
      Doorkeeper::OAuth::ClientIdMetadataDocument.cache.clear
      fetcher = instance_double(Doorkeeper::HttpFetcher)
      allow(fetcher).to receive(:fetch).with(client_id) { document.to_json }
      allow(Doorkeeper::HttpFetcher).to receive(:new).and_return(fetcher)
    end

    it "names the site that vouches for it, and connects it", :aggregate_failures do
      get "/oauth/authorize", params: sign_in_request(client_id)
      expect(main.text).to include("Connect Claude?", "Claude, from claude.ai,")

      token = tokens_for_code(client_id, approved_code(client_id)).fetch("access_token")
      mcp_request("tools/list", token: token)
      expect(response).to have_http_status(:ok)
    end
  end

  context "with another assistant whose site takes its time" do
    before { sign_in user }

    it "keeps no second thread waiting" do
      allow(Doorkeeper::HttpFetcher).to receive(:new)
      OneClientDocumentAtATime::TURN.try_acquire(1) { get "/oauth/authorize", params: sign_in_request("https://slow.example/client.json") }

      expect(main.text).to include("This assistant can't connect")
      expect(Doorkeeper::HttpFetcher).not_to have_received(:new)
    end
  end

  describe "registration" do
    it "keeps a name that can be shown" do
      expect(register_assistant(name: "Cur\u202Esor\n#{'x' * 80}")["client_name"]).to eq("Cur sor #{'x' * 52}")
    end

    it "accepts the address of an app, such as Cursor's" do
      expect(register_assistant(redirect_uris: ["cursor://anysphere.cursor-mcp/oauth/callback"])).to include("client_id")
    end

    it "refuses addresses that can't be trusted with a code", :aggregate_failures do
      [nil, [], "https://a.example", [1], ["http://a.example/"], ["javascript:alert(1)"], ["https://a.example/ https://b.example/"],
       Array.new(11) { |n| "https://a.example/#{n}" }].each do |redirect_uris|
        expect(register_assistant(redirect_uris: redirect_uris)).to include("error" => "invalid_redirect_uri")
        expect(response).to have_http_status(:bad_request)
      end
    end
  end
end
