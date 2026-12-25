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

    it "opens with the cursor in the email", :aggregate_failures do
      get edit_user_registration_path

      expect(cursor).to eq(["user_email"])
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
    it "says that it no longer works, above the form", :aggregate_failures do
      get user_confirmation_path(confirmation_token: "old")

      expect(box).to eq("This link is no longer valid. Enter your email to get a new one.")
      expect(reasons).to be_empty
      expect(keeps_its_place?).to be(false)

      put user_password_path, params: { user: { reset_password_token: "old", password: "password123" } }
      expect(box).to eq("This link is no longer valid. Ask for a new one.")
    end

    it "says so for one that was asked for too long ago, in French", :aggregate_failures do
      user = create(:user, locale: "fr")
      token = user.send_reset_password_instructions
      user.update_columns(reset_password_sent_at: 1.day.ago)
      put user_password_path, params: { user: { reset_password_token: token, password: "password123" } }, headers: french

      expect(box).to eq("Ce lien n'est plus valable. Demandez-en un nouveau.")
    end

    it "says that the email is confirmed already" do
      user = create(:user, email: "me@example.com")
      user.update_columns(confirmation_token: "used", confirmed_at: 1.day.ago)
      get user_confirmation_path(confirmation_token: "used")

      expect(reasons).to eq("user_email" => "This email is already confirmed. You can sign in.")
    end
  end
end
