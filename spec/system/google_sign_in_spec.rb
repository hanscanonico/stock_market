# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Google sign-in" do
  include ActiveJob::TestHelper

  before do
    driven_by(:rack_test)
    mock_google_auth
  end

  context "with a visitor who has no account" do
    it "signs them up from the sign-up page", :aggregate_failures do
      visit new_user_registration_path
      expect { click_button "Continue with Google" }.to change(User, :count).by(1)

      expect(page).to have_text("Successfully authenticated from Google account.")
      expect(User.last).to have_attributes(email: "ada@example.com", confirmed?: true)
    end
  end

  context "with an existing account under the Google email" do
    let!(:user) { create(:user, email: "ada@example.com") }

    it "refuses and sends them to sign in with their password", :aggregate_failures do
      visit new_user_session_path
      click_button "Continue with Google"

      expect(page).to have_text("already signs in with a password").and have_button("Continue with Google")
      expect(user.reload).not_to be_google_connected
    end
  end

  context "with Google refusing the sign-in" do
    before { OmniAuth.config.mock_auth[:google_oauth2] = :access_denied }

    it "returns to the sign-in page with the reason" do
      visit new_user_session_path
      click_button "Continue with Google"

      expect(page).to have_text("Could not authenticate you from Google").and have_button("Continue with Google")
    end
  end

  context "with an email Google has not verified" do
    before { mock_google_auth(email_verified: false) }

    it "refuses to sign in" do
      visit new_user_session_path
      click_button "Continue with Google"

      expect(page).to have_text("Google has not verified this email address")
    end
  end

  context "with a signed-in user on the account page" do
    let(:user) { create(:user, email: "me@example.com") }

    before { login_as(user, scope: :user) }

    it "warns that connecting ends the password" do
      visit edit_user_registration_path

      expect(page).to have_text("Your password will then stop working")
    end

    it "connects Google and stays signed in without a password form", :aggregate_failures do
      visit edit_user_registration_path
      click_button "Connect Google"

      expect(page).to have_text("Your Google account is now connected.")
      expect(page).to have_text("me@example.com").and have_no_field("Current password")
      expect(user.reload.valid_password?("password123")).to be(false)
    end

    context "with the Google account connected to another user" do
      before { create(:user, google_uid: "google-uid-1") }

      it "refuses to connect it" do
        visit edit_user_registration_path
        click_button "Connect Google"

        expect(page).to have_text("already connected to another user")
      end
    end
  end

  context "with a signed-in Google account" do
    let(:user) { create(:user, email: "ada@example.com", google_uid: "google-uid-1") }

    before { login_as(user, scope: :user) }

    it "switches to a password with an emailed link, opened while signed in", :aggregate_failures do
      visit edit_user_registration_path
      perform_enqueued_jobs { click_button "Switch to a password" }
      expect(page).to have_text("We emailed you a link to choose a password.")
      expect(user.reload).to be_google_connected

      link = Capybara.string(ActionMailer::Base.deliveries.sole.body.decoded).find("a[href*='reset_password_token']")[:href]
      visit URI(link).request_uri
      expect(page).to have_text("Choose a new password for ada@example.com").and have_text("This account signs in with Google.")
      fill_in "New password", with: "new-password-1"
      click_button "Change my password"
      expect(page).to have_text("Your password has been changed successfully.")

      visit edit_user_registration_path
      expect(page).to have_field("Current password").and have_button("Connect Google")
      expect(user.reload.valid_password?("new-password-1")).to be(true)
    end
  end

  context "with a Google account resetting its password" do
    let(:user) { create(:user, email: "ada@example.com", google_uid: "google-uid-1") }

    it "becomes a password account", :aggregate_failures do
      visit edit_user_password_path(reset_password_token: user.send_reset_password_instructions)
      fill_in "user_password", with: "new-password-1"
      find("form.auth-form [type=submit]").click

      expect(user.reload).not_to be_google_connected
      expect(user.valid_password?("new-password-1")).to be(true)
    end
  end

  context "without Google credentials configured" do
    before { allow(Devise).to receive(:omniauth_configs).and_return({}) }

    it "shows no Google button" do
      visit new_user_session_path

      expect(page).to have_no_button("Continue with Google")
    end
  end
end
