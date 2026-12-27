# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AI assistants page", :js do
  let(:user) { create(:user) }

  before do
    login_as(user, scope: :user)
    accept_cookie_consent
    page.driver.browser.execute_cdp("Browser.grantPermissions", permissions: %w[clipboardReadWrite clipboardSanitizedWrite])
  end

  after { clear_emulated_width }

  def clipboard = page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")

  it "creates a token to copy, and revokes it", :aggregate_failures do
    visit edit_user_registration_path
    click_link "Connect an assistant"
    fill_in "Name", with: "Laptop"
    click_button "Create a token"

    expect(page).to have_text("Copy it now: we can't show it again.")
    within(".new-token") { click_button "Copy", match: :first }
    expect(page).to have_css(".share-button", exact_text: "Copied!")
    expect(AccessToken.authenticate(clipboard)).to have_attributes(user: user, name: "Laptop")

    accept_confirm { click_button "Revoke" }
    expect(page).to have_text("No token yet.")
    expect(AccessToken.count).to eq(0)
  end

  it "forgets the token once the page is left, also for the Back button", :aggregate_failures do
    visit users_access_tokens_path
    fill_in "Name", with: "Laptop"
    click_button "Create a token"
    expect(page).to have_css(".new-token")

    click_link "Pricing", match: :first
    expect(page).to have_css("h1", text: "Never miss a move on the stocks you follow")
    page.go_back
    expect(page).to have_css("h1", text: "AI assistants")
    expect(page).to have_no_css(".new-token")
  end

  it "fits a small phone in French, with a new token", :aggregate_failures do
    user.update!(locale: "fr")
    emulate_width(320)
    visit users_access_tokens_path
    fill_in "Nom", with: "Ordinateur"
    click_button "Créer un jeton"

    expect(page).to have_css(".new-token")
    expect(page_overflow).to eq(0)
  end
end
