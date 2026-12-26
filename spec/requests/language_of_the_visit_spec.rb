# frozen_string_literal: true

require "rails_helper"

# Sign-up, sign-in, About and a few other pages have one address for both languages.
RSpec.describe "Language of a page with one address, opened from a link" do
  include ActiveJob::TestHelper

  let(:english) { "en-US" }
  let(:french) { "fr-FR" }

  def headers_from(page, browser: english)
    { "Accept-Language" => browser, "Referer" => page.start_with?("/") ? "http://www.example.com#{page}" : page }
  end

  def language_of(path, from:, **)
    get path, headers: headers_from(from, **)
    response.parsed_body.at_css("html")["lang"]
  end

  it "is the one of the page with the link, then of the pages after it", :aggregate_failures do
    expect(language_of(new_user_registration_path, from: "/fr/pricing")).to eq("fr")
    expect(language_of(new_user_session_path, from: new_user_registration_path)).to eq("fr")
  end

  it "is English again from an English page", :aggregate_failures do
    [english, french].each do |browser|
      expect(language_of(about_path, from: "/fr", browser:)).to eq("fr")
      expect(language_of(about_path, from: "/pricing", browser:)).to eq("en")
    end
  end

  it "is not changed by the English prices that another tab brings up to date" do
    get new_user_registration_path, headers: headers_from("/fr")
    get "/live-markets", headers: headers_from("/markets-today")

    expect(language_of(new_user_session_path, from: new_user_registration_path)).to eq("fr")
  end

  it "is the browser's for a reader who has only seen addresses without a language" do
    expect(language_of(about_path, from: "/", browser: french)).to eq("fr")
  end

  it "is the browser's from another site" do
    expect(language_of(about_path, from: "https://elsewhere.example/fr/pricing")).to eq("en")
  end

  it "is the browser's from an address that makes no sense", :aggregate_failures do
    ["", "not an address", "http://www.example.com", "http://www.example.com/%FF%00", "http://www.example.com//fr%"].each do |page|
      expect(language_of(about_path, from: page, browser: french)).to eq("fr"), page
      expect(response).to have_http_status(:ok)
    end
  end

  it "is kept by the error page of a result that does not exist", :aggregate_failures do
    expect(language_of("/alpha-arena/backtests/unknown", from: "/fr/alpha-arena")).to eq("fr")
    expect(response).to have_http_status(:not_found)
  end

  it "becomes the language of the account, from the confirmation email on", :aggregate_failures do
    get new_user_registration_path, headers: headers_from("/fr")
    fields = { email: "new@example.com", password: "password123" }
    post user_registration_path, params: { user: fields, form_stamp: SignupBotTrap.stamp(now: 1.minute.ago) },
                                 headers: headers_from(new_user_registration_path)

    expect(User.last.locale).to eq("fr")
    perform_enqueued_jobs
    expect(ActionMailer::Base.deliveries.last.subject).to eq("Confirmez votre adresse e-mail")
  end

  it "becomes the language of an account opened with Google" do
    mock_google_auth
    get new_user_session_path, headers: headers_from("/fr")
    post user_google_oauth2_omniauth_callback_path, headers: headers_from("https://accounts.google.com/")
    get edit_user_registration_path, headers: headers_from("https://accounts.google.com/")

    expect(User.last.locale).to eq("fr")
  end

  it "is the account's own once signed in" do
    sign_in create(:user, locale: "en")

    expect(language_of(edit_user_registration_path, from: "/fr")).to eq("en")
  end
end
