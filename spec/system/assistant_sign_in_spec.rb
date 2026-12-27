# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Connecting an AI assistant by signing in", :assistant_sign_in, :js do
  let(:user) { create(:user) }
  let(:callback) { "http://127.0.0.1:#{Capybara.current_session.server.port}/about" }
  let(:assistant) do
    Assistants::RegistrationService.call(name: "Helper", redirect_uris: [callback]).assistant
  end

  before { accept_cookie_consent }
  after { clear_emulated_width }

  def question = "/oauth/authorize?#{sign_in_request(assistant.uid, redirect_uri: callback).to_query}"

  it "signs in, approves, and later disconnects it", :aggregate_failures do
    visit question
    fill_in "Email", with: user.email
    fill_in "Password", with: user.password
    click_button "Sign in"

    expect(page).to have_css("h1", text: "Connect an unverified app?").and have_text(user.email)
    click_button "Connect"
    expect(page).to have_css("h1", text: "About")
    code = Rack::Utils.parse_query(URI(page.current_url).query).fetch("code")
    create_token_from(code)

    visit users_access_tokens_path
    accept_confirm { click_button "Disconnect" }
    expect(page).to have_text("Helper is disconnected.").and have_text("None yet.")
  end

  it "goes back to the assistant without a code once refused", :aggregate_failures do
    login_as(user, scope: :user)
    visit question
    click_button "Cancel"

    expect(page).to have_current_path(%r{/about\?error=access_denied}, url: true)
  end

  it "fits a small phone, in French", :aggregate_failures do
    user.update!(locale: "fr")
    login_as(user, scope: :user)
    emulate_width(320)
    visit question
    expect(page).to have_css("h1", text: "Connecter une application non vérifiée ?")
    expect(page_overflow).to eq(0)

    visit "/fr/ai-assistants"
    expect(page).to have_css("h1", text: "VantageLedger dans votre assistant IA")
    expect(page_overflow).to eq(0)
  end

  def create_token_from(code)
    answer = Net::HTTP.post_form(URI("#{callback.delete_suffix('/about')}/oauth/token"),
                                 client_id: assistant.uid, grant_type: "authorization_code", code: code,
                                 redirect_uri: callback, code_verifier: AssistantSignIn::VERIFIER)
    expect(JSON.parse(answer.body)).to include("access_token", "refresh_token")
  end
end
