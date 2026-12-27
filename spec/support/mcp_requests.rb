# frozen_string_literal: true

# Speaks to /mcp as an AI assistant does: JSON-RPC over HTTP, with a personal access token.
module McpRequests
  def mcp_request(method, params = {}, token: nil)
    headers = { "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
    headers["Authorization"] = "Bearer #{token}" if token
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: method, params: params }.to_json, headers: headers
    response.parsed_body
  end

  def call_tool(name, token:, **arguments)
    mcp_request("tools/call", { name: name, arguments: arguments }, token: token).fetch("result")
  end

  # What the model reads: the data of an answer, or its sentence.
  def answer_to(name, token:, **)
    text = call_tool(name, token: token, **).fetch("content").sole.fetch("text")
    text.start_with?("{") ? JSON.parse(text) : text
  end

  # As the user whose token the spec defines.
  def ask(name, **) = answer_to(name, token: token, **)

  def refusal_of(name, **)
    refused = call_tool(name, token: token, **)
    expect(refused["isError"]).to be(true)
    refused.fetch("content").sole.fetch("text")
  end

  # What the site shows its user.
  def main_text = response.parsed_body.at_css("main").text.squish

  def token_of(user) = AccessToken.create!(user: user, name: "Spec").secret
end

RSpec.configure { |config| config.include McpRequests, type: :request }
