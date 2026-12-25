# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Refused account forms" do
  let(:french) { { "Accept-Language" => "fr" } }

  def main = response.parsed_body.at_css("main")
  def box = main.at_css("[role=alert]")&.text&.strip
  def reasons = main.css(".is-invalid").to_h { |field| [field["id"], main.at_css("[id=#{field['aria-describedby'].split.first}]").text] }
  def cursor = main.css("[autofocus]").pluck("id")
  def keeps_its_place? = response.parsed_body.at_css("meta[name=turbo-refresh-scroll]")&.[]("content") == "preserve"

  describe "signing up" do
    def sign_up(headers: {}, **fields)
      post user_registration_path, headers: headers,
                                   params: { user: { email: "new@example.com", password: "password123" }.merge(fields),
                                             form_stamp: SignupBotTrap.stamp(now: 1.minute.ago) }
    end

    it "says what is wrong under each field, with the cursor in the first one", :aggregate_failures do
      create(:user, email: "me@example.com")
      sign_up(email: "me@example.com", password: "abc")

      expect(response).to have_http_status(:unprocessable_content)
      expect(reasons).to eq("user_email" => "This email is already taken",
                            "user_password" => "Password is too short (minimum 6 characters)")
      expect(main.at_css("#user_password")["aria-describedby"]).to eq("user_password_error user_password_hint")
      expect(cursor).to eq(["user_email"])
      expect(box).to be_nil
      expect(keeps_its_place?).to be(true)
    end

    it "leaves an email that is right for the password below it", :aggregate_failures do
      sign_up(password: "abc", headers: french)

      expect(reasons).to eq("user_password" => "Le mot de passe est trop court (minimum 6 caractères)")
      expect(cursor).to eq(["user_password"])
    end
  end

  describe "changing an account" do
    let(:user) { create(:user, email: "me@example.com") }

    before { sign_in user }

    def change(**fields) = patch(user_registration_path, params: { user: { email: "new@example.com" }.merge(fields) })

    it "asks for the current password, at its field", :aggregate_failures do
      change
      expect(reasons).to eq("user_current_password" => "Enter your current password to save your changes")
      expect(cursor).to eq(["user_current_password"])

      change(current_password: "wrong")
      expect(reasons).to eq("user_current_password" => "This isn't your current password")
      expect(user.reload.email).to eq("me@example.com")
    end

    it "opens without taking the cursor to one of its fields", :aggregate_failures do
      get edit_user_registration_path

      expect(cursor).to be_empty
      expect(keeps_its_place?).to be(false)
    end
  end

  describe "a page opened while the password was still asked for twice" do
    let(:user) { create(:user, email: "me@example.com") }
    let(:different) { { password: "new-password-1", password_confirmation: "new-password-2" } }

    def sign_up(**passwords)
      post user_registration_path, params: { user: { email: "new@example.com", **passwords }, form_stamp: SignupBotTrap.stamp(now: 1.minute.ago) }
    end

    it "is refused at the field if the two differ", :aggregate_failures do
      sign_up(**different)
      expect(reasons).to eq("user_password" => "Passwords don't match")
      expect(cursor).to eq(["user_password"])

      put user_password_path, params: { user: { reset_password_token: user.send_reset_password_instructions, **different } }
      expect(reasons).to eq("user_password" => "Passwords don't match")

      sign_in user
      patch user_registration_path, params: { user: { email: user.email, current_password: "password123", **different } }
      expect(reasons).to eq("user_password" => "Passwords don't match")
      expect(user.reload.valid_password?("password123")).to be(true)
    end

    it "is accepted if they are the same" do
      expect { sign_up(password: "new-password-1", password_confirmation: "new-password-1") }.to change(User, :count).by(1)
    end
  end

  describe "a link from an email" do
    let(:user) { create(:user, email: "me@example.com") }

    def fields = main.css("form.auth-form .form-input").to_h { |field| [field["id"], field["value"]] }

    it "says on arrival that it no longer works, above the form that sends another one", :aggregate_failures do
      { user_confirmation_path(confirmation_token: "old") => "This link is no longer valid. Enter your email",
        user_unlock_path(unlock_token: "old") => "This link is no longer valid. If you opened it before, your account is unlocked",
        edit_user_password_path(reset_password_token: "old") => "This link is no longer valid: only the latest one works, and only once.",
        user_confirmation_path => "This link is not complete.",
        user_unlock_path => "This link is not complete.",
        edit_user_password_path => "This link is not complete." }.each do |link, reason|
        get link

        expect(box).to start_with(reason)
        expect(reasons).to be_empty
        expect(fields.keys).to eq(["user_email"])
        expect(keeps_its_place?).to be(false)
      end
    end

    it "fills in the email of one that was asked for too long ago, in French", :aggregate_failures do
      token = user.send_reset_password_instructions
      user.update_columns(reset_password_sent_at: 1.day.ago)

      get edit_user_password_path(reset_password_token: token), headers: french
      expect(box).to eq("Ce lien a expiré\u00a0: il ne fonctionne que quelques heures. Demandez-en un nouveau ci-dessous.")
      expect(fields).to eq("user_email" => "me@example.com")

      put user_password_path, params: { user: { reset_password_token: token, password: "new-password-1" } }, headers: french
      expect(box).to eq("Ce lien a expiré\u00a0: il ne fonctionne que quelques heures. Demandez-en un nouveau ci-dessous.")
      expect(fields).to eq("user_email" => "me@example.com")
      expect(user.reload.valid_password?("password123")).to be(true)
    end

    it "names the account it is for, also once a password is refused", :aggregate_failures do
      token = user.send_reset_password_instructions
      get edit_user_password_path(reset_password_token: token)
      expect(main.text).to include("Choose a new password for me@example.com")
      expect(main.at_css("input[autocomplete=username]")["value"]).to eq("me@example.com")
      expect(main.css(".form-notice")).to be_empty
      expect(reasons).to be_empty
      expect(box).to be_nil

      put user_password_path, params: { user: { reset_password_token: token, password: "abc" } }
      expect(main.text).to include("Choose a new password for me@example.com")
      expect(reasons).to eq("user_password" => "Password is too short (minimum 6 characters)")
    end

    it "confirms an email as often as it is opened, since mail scanners open it before its reader", :aggregate_failures do
      user.update_columns(confirmation_token: "used", confirmed_at: 1.day.ago)
      get user_confirmation_path(confirmation_token: "used")

      expect(response).to redirect_to(new_user_session_path)
      expect(flash[:notice]).to eq("Your email address has been successfully confirmed.")
    end

    it "keeps Google connected as long as the new password is refused", :aggregate_failures do
      user.update!(google_uid: "google-1")
      put user_password_path, params: { user: { reset_password_token: user.send_reset_password_instructions, password: "abc" } }

      expect(reasons).to eq("user_password" => "Password is too short (minimum 6 characters)")
      expect(user.reload).to be_google_connected
    end

    it "chooses a password for its own account, and says so to someone signed in to another", :aggregate_failures do
      sign_in create(:user, email: "other@example.com")
      token = user.send_reset_password_instructions
      get edit_user_password_path(reset_password_token: token)
      expect(main.at_css(".form-notice").text)
        .to eq("You are signed in as other@example.com. Once you choose a password, you will be signed in as me@example.com instead.")

      put user_password_path, params: { user: { reset_password_token: token, password: "new-password-1" } }
      get edit_user_registration_path
      expect(fields).to include("user_email" => "me@example.com")
    end

    it "answers with the page that sends another one, whatever format was asked for" do
      get edit_user_password_path(reset_password_token: "old", format: :json)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "is sent again to someone signed in, who stays on the account page" do
      sign_in user
      post user_password_path, params: { user: { email: user.email } }

      expect(response).to redirect_to(edit_user_registration_path)
    end
  end
end
