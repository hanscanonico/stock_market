# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Language of an account" do
  include ActiveJob::TestHelper

  let(:french) { { "Accept-Language" => "fr-FR,fr;q=0.9" } }
  let(:english) { { "Accept-Language" => "en-US" } }

  def sign_in_with_password(user, headers)
    post user_session_path, params: { user: { email: user.email, password: "password123" } }, headers:
  end

  def page_language(headers)
    get "/about", headers: headers
    response.parsed_body.at_css("html")["lang"]
  end

  it "is the one of the sign-up page, from the confirmation email on", :aggregate_failures do
    fields = { email: "new@example.com", password: "password123", password_confirmation: "password123" }
    post user_registration_path, params: { user: fields, form_stamp: SignupBotTrap.stamp(now: 1.minute.ago) }, headers: french

    expect(User.last.locale).to eq("fr")
    perform_enqueued_jobs
    expect(ActionMailer::Base.deliveries.last.subject).to eq("Confirmez votre adresse e-mail")
  end

  it "is learned at the sign-in for an account without one, then kept", :aggregate_failures do
    user = create(:user)

    sign_in_with_password(user, french)
    expect(user.reload.locale).to eq("fr")

    delete destroy_user_session_path
    sign_in_with_password(user, english)
    expect(user.reload.locale).to eq("fr")
    expect(page_language(english)).to eq("fr")
  end

  it "is learned from the account's own pages, not from a public one, whose address chose the language", :aggregate_failures do
    mock_google_auth
    post user_google_oauth2_omniauth_callback_path, headers: french
    get root_path, headers: french
    expect(User.last.locale).to be_nil

    get edit_user_registration_path, headers: { "Accept-Language" => "de" }
    expect(User.last.locale).to be_nil

    get edit_user_registration_path, headers: french
    expect(User.last.locale).to eq("fr")
  end

  it "follows the choice made on the account page, on every device", :aggregate_failures do
    user = create(:user, locale: "fr")
    sign_in user
    post switch_locale_path(locale: :en)
    reset!
    sign_in user.reload

    expect(page_language(french)).to eq("en")
  end

  it "can't be set to one the site doesn't have" do
    expect(build(:user, locale: "de")).not_to be_valid
  end
end
