# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Locale" do
  before { driven_by(:rack_test) }

  describe "guest user" do
    it "has no locale buttons in the navbar" do
      visit root_path
      expect(page).to have_no_button("Passer en français")
    end

    it "uses browser Accept-Language header" do
      page.driver.header("Accept-Language", "fr-FR,fr;q=0.9")
      visit about_path
      expect(page).to have_text(I18n.t("nav.assets", locale: :fr))
    end

    it "keeps an unprefixed public page in English for French browsers" do
      page.driver.header("Accept-Language", "fr-FR,fr;q=0.9")
      visit root_path
      expect(page).to have_current_path("/")
      expect(page).to have_text(I18n.t("nav.assets", locale: :en))
      expect(page).to have_link("Version française", href: "/fr")
    end

    it "switches a public page to French through its URL" do
      visit root_path
      click_link "Version française"
      expect(page).to have_current_path("/fr")
      expect(page).to have_css('html[lang="fr"]', visible: :all)
      expect(page).to have_link("English version", href: "/")
    end

    it "stays in French from a French page to the sign-up form and its links" do
      visit "/fr/pricing"
      within(".navbar") { click_link "Inscription" }
      expect(page).to have_css("h1", text: "Créer un compte gratuit")

      within(".site-footer") { click_link "À propos" }
      expect(page).to have_css("h1", text: "À propos de VantageLedger")
    end

    it "translates the placeholder of the sign-in page" do
      page.driver.header("Accept-Language", "fr-FR,fr;q=0.9")
      visit new_user_session_path
      expect(find_field("user[email]")["placeholder"]).to eq(I18n.t("devise.shared.placeholders.email", locale: :fr))
    end

    it "falls back to English for unsupported language" do
      page.driver.header("Accept-Language", "de-DE,de;q=0.9")
      visit about_path
      expect(page).to have_text(I18n.t("nav.assets", locale: :en))
    end

    it "marks the document language as English by default" do
      visit root_path
      expect(page).to have_css('html[lang="en"]', visible: :all)
    end

    it "marks the document language as French for French browsers" do
      page.driver.header("Accept-Language", "fr-FR,fr;q=0.9")
      visit about_path
      expect(page).to have_css('html[lang="fr"]', visible: :all)
    end
  end

  it "follows the page one is on, back on it from the other language", :js do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    visit "/fr/pricing"
    wait_for_turbo { click_link "English version" }
    wait_for_turbo { page.go_back }
    within(".navbar") { click_link "Inscription" }

    expect(page).to have_css("h1", text: "Créer un compte gratuit")
  end

  describe "signed-in user" do
    let(:user) { create(:user) }

    before { login_as(user, scope: :user) }

    it "says on the account page which language is in use, and offers the other one" do
      visit edit_user_registration_path
      expect(page).to have_text("The site and your emails are in English.").and have_css("button[lang=fr]", text: "Passer en français")
    end

    it "has no locale buttons in the navbar" do
      visit root_path
      expect(page).to have_no_button("Passer en français")
    end

    it "switches locale to French", :aggregate_failures do
      visit edit_user_registration_path
      click_button "Passer en français"
      expect(page).to have_text("Le site et vos e-mails sont en français.").and have_button("Switch to English")
      expect(page).to have_css("label", text: "Mot de passe actuel")
    end

    it "persists locale across pages after switching" do
      visit edit_user_registration_path
      click_button "Passer en français"
      visit about_path
      expect(page).to have_text(I18n.t("nav.assets", locale: :fr))
    end

    it "links public pages to their French URLs after switching" do
      visit edit_user_registration_path
      click_button "Passer en français"
      visit about_path
      click_link I18n.t("nav.assets", locale: :fr), match: :first
      expect(page).to have_current_path(%r{\A/fr(/|\z)})
    end
  end
end
