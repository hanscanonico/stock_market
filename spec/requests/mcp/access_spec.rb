# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Access to the MCP server" do
  let(:user) { create(:user) }

  it "refuses a missing, wrong or revoked token", :aggregate_failures do
    revoked = AccessToken.create!(user: user, name: "Old laptop")
    revoked.destroy!

    [nil, "vl_wrong", revoked.secret].each do |token|
      mcp_request("tools/list", token: token)

      expect(response).to have_http_status(:unauthorized)
      expect(response.headers["WWW-Authenticate"]).to start_with("Bearer")
      expect(response.parsed_body["error"]["message"]).to include("access token")
    end
  end

  it "reads the scheme of the header in any case" do
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
                 headers: { "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream", "Authorization" => "bearer #{token_of(user)}" }

    expect(response).to have_http_status(:ok)
  end

  it "doesn't take the session of a signed-in browser for a token" do
    sign_in user
    mcp_request("tools/list")

    expect(response).to have_http_status(:unauthorized)
  end

  it "greets an assistant that has a token, and tells it what it can ask", :aggregate_failures do
    token = token_of(user)
    greeting = mcp_request("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "spec", version: "1" } }, token: token)

    expect(greeting["result"]).to include("protocolVersion" => "2025-06-18")
    expect(greeting["result"]["serverInfo"]["title"]).to eq("VantageLedger")
    expect(mcp_request("tools/list", token: token)["result"]["tools"].pluck("name")).to include("search_assets")
  end

  it "accepts the notification that ends the greeting" do
    post "/mcp", params: { jsonrpc: "2.0", method: "notifications/initialized" }.to_json,
                 headers: { "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream", "Authorization" => "Bearer #{token_of(user)}" }

    expect(response).to have_http_status(:accepted)
  end

  it "says that it has no stream to open" do
    get "/mcp", headers: { "Accept" => "text/event-stream", "Authorization" => "Bearer #{token_of(user)}" }

    expect(response).to have_http_status(:method_not_allowed)
  end

  it "reports a tool that fails, and tells the assistant nothing of how", :aggregate_failures do
    allow(Assets::QuickSearch).to receive(:new).and_raise("a secret of the database")
    allow(Rails.logger).to receive(:error)
    result = call_tool("search_assets", token: token_of(user), query: "apple")

    expect(result["isError"]).to be(true)
    expect(result["content"].sole["text"]).to eq("Something went wrong on our side, and we have been told. Try again later.")
    expect(Rails.logger).to have_received(:error).with(/a secret of the database/)
  end

  it "answers a request it can't take without reporting it as a failure of ours", :aggregate_failures do
    allow(Rails.logger).to receive(:error)
    answer = mcp_request("tools/call", { name: "no_such_tool", arguments: {} }, token: token_of(user))

    expect(answer["error"]).to include("code" => -32_602, "data" => "Tool not found: no_such_tool")
    expect(Rails.logger).not_to have_received(:error)
  end

  it "keeps the time a token was last used" do
    token = AccessToken.create!(user: user, name: "Laptop")

    expect { mcp_request("tools/list", token: token.secret) }.to change { token.reload.last_used_at }.from(nil)
  end
end
