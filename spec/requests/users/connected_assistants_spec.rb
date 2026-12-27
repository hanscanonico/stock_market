# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assistants connected by signing in", :assistant_sign_in do
  let(:user) { create(:user) }

  def main_text = response.parsed_body.at_css("main").text.squish

  before { sign_in user }

  it "lists them, and stops one at once without the others", :aggregate_failures do
    stopped = connect_assistant(name: "Laptop helper")
    kept = connect_assistant(name: "Phone helper")
    get users_access_tokens_path
    expect(main_text).to include("Laptop helper Last used", "Phone helper Last used")

    delete users_connected_assistant_path(Doorkeeper::Application.find_by!(uid: stopped[:client_id]))
    expect(flash[:notice]).to eq("Laptop helper is disconnected.")
    get users_access_tokens_path
    expect(main_text).to include("Phone helper Last used")
    expect(main_text).not_to include("Laptop helper Last used")

    mcp_request("tools/list", token: stopped[:access_token])
    expect(response).to have_http_status(:unauthorized)
    expect(exchange(stopped[:client_id], grant_type: "refresh_token", refresh_token: stopped[:refresh_token])).to include("error" => "invalid_grant")
    mcp_request("tools/list", token: kept[:access_token])
    expect(response).to have_http_status(:ok)
  end

  it "also stops one whose code wasn't used yet" do
    connected = connect_assistant
    code = approved_code(connected[:client_id])
    delete users_connected_assistant_path(Doorkeeper::Application.find_by!(uid: connected[:client_id]))

    expect(tokens_for_code(connected[:client_id], code)).to include("error" => "invalid_grant")
  end

  it "leaves those of others alone", :aggregate_failures do
    theirs = connect_assistant(name: "Theirs")
    sign_in create(:user)
    get users_access_tokens_path
    expect(main_text).not_to include("Theirs")

    delete users_connected_assistant_path(Doorkeeper::Application.find_by!(uid: theirs[:client_id]))
    expect(response).to have_http_status(:not_found)
    mcp_request("tools/list", token: theirs[:access_token])
    expect(response).to have_http_status(:ok)
  end

  it "counts their calls with those of the access tokens" do
    AssistantUsage.create!(user: user, used_on: Date.current, calls: 50)

    expect(answer_to("get_watchlist", token: connect_assistant[:access_token])).to include("50 calls a day", "/pricing")
  end

  it "disconnects them with the account", :aggregate_failures do
    token = connect_assistant[:access_token]
    user.destroy!

    mcp_request("tools/list", token: token)
    expect(response).to have_http_status(:unauthorized)
  end
end
