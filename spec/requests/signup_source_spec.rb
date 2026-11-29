# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Signup source", type: :request do
  let(:user_params) { { email: "new@example.com", password: "password123", password_confirmation: "password123" } }

  before { allow(Rails.configuration.x).to receive(:signup_minimum_fill_seconds).and_return(0) }

  def sign_up
    post user_registration_path, params: { user: user_params, form_stamp: SignupBotTrap.stamp(now: 1.minute.ago) }
  end

  def signup_attributes
    User.find_by!(email: "new@example.com")
        .slice(:signup_source, :signup_medium, :signup_campaign, :signup_landing_path).symbolize_keys
  end

  context "with a visit from a UTM link" do
    it "stores the campaign it came from" do
      get articles_path, params: { utm_source: "reddit", utm_medium: "social", utm_campaign: "rsi-guide" }
      sign_up

      expect(signup_attributes).to eq(signup_source: "reddit", signup_medium: "social",
                                      signup_campaign: "rsi-guide", signup_landing_path: articles_path)
    end
  end

  context "with a visit referred by another site" do
    it "stores the referring site" do
      get articles_path, headers: { "Referer" => "https://www.bing.com/search?q=rsi" }
      sign_up

      expect(signup_attributes).to include(signup_source: "bing.com", signup_medium: "referral")
    end
  end

  context "with a later visit from another source in the same session" do
    it "keeps the first one" do
      get articles_path, params: { utm_source: "reddit" }
      get root_path, headers: { "Referer" => "https://www.bing.com/" }
      sign_up

      expect(signup_attributes).to include(signup_source: "reddit")
    end
  end

  context "with a Google sign-up" do
    before { mock_google_auth(email: "new@example.com") }

    def sign_up_with_google
      post user_google_oauth2_omniauth_authorize_path
      get user_google_oauth2_omniauth_callback_path, headers: { "Referer" => "https://accounts.google.com/" }
    end

    it "stores the source of the visit before it" do
      get articles_path, params: { utm_source: "newsletter", utm_medium: "email" }
      sign_up_with_google

      expect(signup_attributes).to include(signup_source: "newsletter", signup_medium: "email")
    end

    it "does not take Google's sign-in page for the source" do
      sign_up_with_google

      expect(signup_attributes).to include(signup_source: "direct")
    end
  end

  context "with a cancelled Google sign-in before an email signup" do
    before { OmniAuth.config.mock_auth[:google_oauth2] = :access_denied }

    it "does not take Google's sign-in page for the source" do
      post user_google_oauth2_omniauth_authorize_path
      get user_google_oauth2_omniauth_callback_path
      get new_user_session_path, headers: { "Referer" => "https://accounts.google.com/" }
      sign_up

      expect(signup_attributes).to include(signup_source: "direct")
    end
  end

  context "with a visitor who signs in to an existing account" do
    it "drops the remembered source" do
      get articles_path, params: { utm_source: "reddit" }
      sign_in create(:user)
      get root_path

      expect(session).not_to have_key(:signup_source)
    end
  end

  context "without any source" do
    it "stores the signup as direct" do
      get root_path
      sign_up

      expect(signup_attributes).to eq(signup_source: "direct", signup_medium: nil,
                                      signup_campaign: nil, signup_landing_path: nil)
    end
  end
end
