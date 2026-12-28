# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A visitor who asks for a member's page" do
  let(:member) { create(:user) }

  def after_signing_in
    post user_session_path, params: { user: { email: member.email, password: member.password } }
    URI(response.location).path
  end

  it "is asked to sign in, then gets the page", :aggregate_failures do
    get watchlist_path
    expect(response).to redirect_to(new_user_session_path)
    expect(flash[:alert]).to eq(I18n.t("devise.failure.unauthenticated"))

    expect(after_signing_in).to eq("/watchlist")
  end

  it "isn't taken there for having hovered its link", :aggregate_failures do
    get watchlist_path, headers: { "X-Sec-Purpose" => "prefetch" }
    expect(response).to have_http_status(:no_content)

    expect(after_signing_in).to eq("/")
  end
end
