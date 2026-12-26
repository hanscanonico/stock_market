# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Access tokens of AI assistants" do
  let(:user) { create(:user) }

  def main = response.parsed_body.at_css("main")

  it "asks a visitor to sign in" do
    get users_access_tokens_path
    expect(response).to redirect_to(new_user_session_path)
  end

  context "with a signed-in user" do
    before { sign_in user }

    it "shows a new token once, on a page that no cache keeps", :aggregate_failures do
      post users_access_tokens_path, params: { access_token: { name: "Laptop" } }
      follow_redirect!

      secret = main.text[/vl_\w+/]
      expect(AccessToken.authenticate(secret)).to have_attributes(user: user, name: "Laptop")
      expect(response.headers["Cache-Control"]).to include("no-store")

      get users_access_tokens_path
      expect(main.text).to include("Laptop")
      expect(response.body).not_to include(secret)
    end

    it "wants a name", :aggregate_failures do
      post users_access_tokens_path, params: { access_token: { name: " " } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(AccessToken.count).to eq(0)
    end

    it "gives the address of the server and today's calls", :aggregate_failures do
      AssistantUsage.create!(user: user, used_on: Date.current, calls: 12)
      get users_access_tokens_path

      expect(main.text.squish).to include("http://www.example.com/mcp", "12 of the 50 calls")
      expect(main.at_css("a[href='/pricing']")).to be_present
    end

    it "tells a Pro user of the pace alone", :aggregate_failures do
      user.update!(plan: "pro")
      get users_access_tokens_path

      expect(main.text.squish).to include("no daily limit", "30 calls a minute")
      expect(main.at_css("a[href='/pricing']")).to be_nil
    end

    it "revokes a token of theirs, which stops working at once", :aggregate_failures do
      token = AccessToken.create!(user: user, name: "Laptop")
      delete users_access_token_path(token)

      expect(response).to redirect_to(users_access_tokens_path)
      mcp_request("tools/list", token: token.secret)
      expect(response).to have_http_status(:unauthorized)
    end

    it "leaves the tokens of others alone", :aggregate_failures do
      token = AccessToken.create!(user: create(:user), name: "Theirs")
      get users_access_tokens_path
      expect(main.text).not_to include("Theirs")

      delete users_access_token_path(token)
      expect(response).to have_http_status(:not_found)
      expect(AccessToken.exists?(token.id)).to be(true)
    end

    it "deletes them with the account" do
      AccessToken.create!(user: user, name: "Laptop")
      AssistantUsage.create!(user: user, used_on: Date.current)

      expect { user.destroy! }.to change(AccessToken, :count).to(0).and change(AssistantUsage, :count).to(0)
    end
  end
end
