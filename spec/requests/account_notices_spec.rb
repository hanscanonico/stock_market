# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The emails that say how an account can be opened has changed" do
  include ActiveJob::TestHelper

  let(:user) { create(:user, email: "me@example.com") }

  # Every email that left since the last call, as [address, subject, text].
  def sent
    perform_enqueued_jobs
    ActionMailer::Base.deliveries.map { |email| [email.to.sole, email.subject, Nokogiri::HTML5(email.body.decoded).text.squish] }
                      .tap { ActionMailer::Base.deliveries.clear }
  end

  def links
    perform_enqueued_jobs
    Nokogiri::HTML5(ActionMailer::Base.deliveries.sole.body.decoded).css("a").pluck("href")
  end

  def change_account(**fields) = patch(user_registration_path, params: { user: { current_password: "password123", **fields } })

  def continue_with_google
    post user_google_oauth2_omniauth_authorize_path
    follow_redirect!
  end

  def choose_password(token = user.send_reset_password_instructions)
    put user_password_path, params: { user: { reset_password_token: token, password: "another-pass-1" } }
  end

  context "with a new password" do
    it "go to the account's address, with the way to choose another one and what that leaves open", :aggregate_failures do
      sign_in user
      change_account(password: "another-pass-1")
      expect(links).to eq(%w[http://example.com/users/password/new http://example.com/users/access_tokens
                             mailto:support@vantage-ledger.com])

      expect(sent).to contain_exactly(["me@example.com", "Your password was changed", a_string_including("If it wasn't you")])
    end

    it "follow one chosen with an emailed link, once, also in place of a Google account" do
      user.update!(google_uid: "google-uid-1")
      token = user.send_reset_password_instructions
      sent
      choose_password(token)

      expect(sent.map(&:second)).to eq(["Your password was changed"])
    end

    it "leave the link that confirms a new account as it was", :aggregate_failures do
      newcomer = create(:user, :unconfirmed)
      confirmation = newcomer.confirmation_token
      choose_password(newcomer.send_reset_password_instructions)

      expect(newcomer.reload).to be_valid_password("another-pass-1")
      expect(newcomer.confirmation_token).to eq(confirmation)
    end

    it "are not sent for one that was refused, nor for a new account", :aggregate_failures do
      sign_in user
      change_account(password: "another-pass-1", current_password: "wrong")

      expect(response).to have_http_status(:unprocessable_content)
      expect(sent).to be_empty
    end

    it "are not sent for one that wasn't saved in the end" do
      member = user
      User.transaction do
        member.update!(password: "another-pass-1")
        raise ActiveRecord::Rollback
      end

      expect(sent).to be_empty
    end
  end

  context "with a new address" do
    before { sign_in user }

    it "tell the old one at once, and name the new one", :aggregate_failures do
      change_account(email: "new@example.com")
      token = user.reload.confirmation_token
      User.confirm_by_token(token)

      expect(user.reload.email).to eq("new@example.com")
      expect(sent).to contain_exactly(
        ["me@example.com", "Your email address is about to change", a_string_including("to use new@example.com instead of me@example.com")],
        ["new@example.com", "Confirm your email address", a_string_including("Confirm that new@example.com")]
      )
    end

    {
      "with an emailed link" => -> { choose_password },
      "on the account page" => -> { change_account(password: "another-pass-1") }
    }.each do |way, choose|
      it "keep their promise: a password chosen #{way} cancels the change", :aggregate_failures do
        change_account(email: "new@example.com")
        link = user_confirmation_path(confirmation_token: user.reload.confirmation_token)
        instance_exec(&choose)
        expect(user.reload).to have_attributes(email: "me@example.com", unconfirmed_email: nil)

        get link
        expect(response.parsed_body.at_css("main").text).to include("This link is no longer valid.")
        expect(user.reload.email).to eq("me@example.com")
      end
    end

    it "leave alone a change that waits while nobody chooses a password" do
      change_account(email: "new@example.com")
      user.reload.update!(locale: "fr")

      expect(user.reload.unconfirmed_email).to eq("new@example.com")
    end

    it "leave alone a change asked for with the new password, also for the second time" do
      change_account(email: "new@example.com")
      change_account(email: "new@example.com", password: "another-pass-1")
      User.confirm_by_token(user.reload.confirmation_token)

      expect(user.reload.email).to eq("new@example.com")
    end
  end

  context "with a Google account" do
    before { mock_google_auth(email: "someone@example.com") }

    it "name the one that was connected, once", :aggregate_failures do
      sign_in user
      continue_with_google

      expect(user.reload).to be_google_connected
      expect(sent).to contain_exactly(["me@example.com", "Your account is connected to Google",
                                       a_string_including("the Google account someone@example.com")])
    end

    it "are not sent to someone who signs up or comes back with it, also from a page opened before", :aggregate_failures do
      continue_with_google
      delete destroy_user_session_path
      2.times { continue_with_google }

      expect(User.sole).to be_google_connected
      expect(sent).to be_empty
    end

    it "are not sent for an address nobody had confirmed yet", :aggregate_failures do
      unconfirmed = create(:user, :unconfirmed, email: "someone@example.com")
      sent
      continue_with_google

      expect(unconfirmed.reload).to be_google_connected
      expect(sent).to be_empty
    end

    it "leave a change of address asked for before it as it was" do
      sign_in user
      change_account(email: "new@example.com")
      continue_with_google

      expect(user.reload.unconfirmed_email).to eq("new@example.com")
    end
  end

  context "with an AI assistant", :assistant_sign_in do
    before { sign_in user }

    it "name a new access token" do
      post users_access_tokens_path, params: { access_token: { name: "My laptop" } }

      expect(sent).to contain_exactly(["me@example.com", "An assistant can now use your account", a_string_including("“My laptop”")])
    end

    it "name one that was allowed to sign in, and none that was refused", :aggregate_failures do
      client_id = register_assistant(name: "Helper").fetch("client_id")
      delete "/oauth/authorize", params: sign_in_request(client_id)
      expect(sent).to be_empty

      approved_code(client_id)
      expect(sent.sole.last).to include("“Helper”")
    end

    it "are not sent for a token without a name" do
      post users_access_tokens_path, params: { access_token: { name: " " } }

      expect(sent).to be_empty
    end
  end
end
