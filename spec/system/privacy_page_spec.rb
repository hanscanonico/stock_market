# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Privacy page", type: :system do
  before { driven_by(:rack_test) }

  it "is reachable from the footer" do
    visit root_path

    within(".site-footer") { click_link "Privacy" }

    expect(page).to have_current_path(privacy_path)
    expect(page).to have_css("h1", text: "Privacy policy")
  end

  it "says what Google sign-in shares" do
    visit privacy_path

    expect(page).to have_text("we receive your email address and your Google account identifier")
  end

  it "stays readable before the cookie choice" do
    visit privacy_path

    expect(page).to have_css(".cookie-overlay-off", visible: :all)
  end

  it "keeps the cookie wall on other pages" do
    visit root_path

    expect(page).to have_no_css(".cookie-overlay-off", visible: :all)
  end

  context "with a French browser" do
    before { page.driver.header("Accept-Language", "fr-FR,fr;q=0.9") }

    it "serves the policy in French" do
      visit privacy_path

      expect(page).to have_css("h1", text: "Politique de confidentialité")
    end
  end
end
