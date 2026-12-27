# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Staying signed in" do
  include ActiveSupport::Testing::TimeHelpers

  let(:member) { create(:user, google_uid: "google-123") }

  def sign_in_with_google
    mock_google_auth(uid: member.google_uid, email: member.email)
    get "/users/auth/google_oauth2/callback"
  end

  def sign_in_with_password(**)
    post user_session_path, params: { user: { email: member.email, password: member.password, ** } }
  end

  def signed_in?
    get edit_user_registration_path
    response.successful?
  end

  # A browser that is closed keeps only the cookies that have a date.
  def come_back_after(time)
    kept = cookies["remember_user_token"]
    reset!
    cookies["remember_user_token"] = kept if kept.present?
    travel(time)
  end

  def months_remembered = Devise.remember_for.in_months.round

  def box = response.parsed_body.at_css("input[type=checkbox][name='user[remember_me]']")

  it "lasts three months from the last visit for a member who came through Google", :aggregate_failures do
    sign_in_with_google
    3.times do
      come_back_after(80.days)
      expect(signed_in?).to be(true)
    end

    come_back_after(Devise.remember_for + 1.day)
    expect(signed_in?).to be(false)
  end

  it "does with a password too, unless the member unticks the box", :aggregate_failures do
    get new_user_session_path
    expect(box["checked"]).to be_present

    sign_in_with_password(remember_me: "1")
    come_back_after(80.days)
    expect(signed_in?).to be(true)

    reset!
    sign_in_with_password(remember_me: "0")
    expect(signed_in?).to be(true)
    come_back_after(3.hours)
    expect(signed_in?).to be(false)
  end

  context "when the password is wrong" do
    it "leaves the box as it was" do
      sign_in_with_password(password: "not the one", remember_me: "0")

      expect(box["checked"]).to be_nil
    end
  end

  it "ends in every browser once the member signs out", :aggregate_failures do
    sign_in_with_google
    copied = cookies["remember_user_token"]
    delete destroy_user_session_path
    expect(signed_in?).to be(false)

    cookies["remember_user_token"] = copied
    expect(signed_in?).to be(false)
  end

  it "ends after two idle hours for an admin, however they signed in", :aggregate_failures do
    member.update!(role: :admin)
    [-> { sign_in_with_google }, -> { sign_in_with_password(remember_me: "1") }].each do |sign_in|
      sign_in.call
      expect(signed_in?).to be(true)
      travel(3.hours)
      expect(signed_in?).to be(false)
    end
  end

  it "does for a member who became an admin since" do
    sign_in_with_google
    member.update!(role: :admin)
    come_back_after(3.hours)

    expect(signed_in?).to be(false)
  end

  it "is on the privacy page, with its length" do
    texts = %w[en fr].map do |language|
      get privacy_path, headers: { "Accept-Language" => language }
      response.parsed_body.at_css("main").text
    end

    expect(texts).to match([include("for up to #{months_remembered} months after your last visit"),
                            include("au plus #{months_remembered} mois après votre dernière visite")])
  end
end
