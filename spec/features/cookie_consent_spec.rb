# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Cookie Consent", type: :feature, js: true do
  # capybara.rb sets consent only after its first visit to "/", so that page rendered without it;
  # re-visit before asserting on consent present at load time.
  def clear_cookie_consent
    page.execute_script("localStorage.removeItem('cookie_consent')")
    visit current_path
  end

  describe "banner display" do
    context "with no consent stored" do
      it "shows the banner" do
        clear_cookie_consent

        expect(page).to have_css(".cookie-banner:not([hidden])")
      end

      it "stops telling the server that consent was given" do
        visit root_path
        expect(page.evaluate_script("document.cookie")).to include("cookie_consent=accepted")

        clear_cookie_consent

        expect(page).to have_css(".cookie-banner:not([hidden])")
        expect(page.evaluate_script("document.cookie")).not_to include("cookie_consent")
      end
    end

    context "with consent already accepted" do
      it "hides the banner" do
        visit root_path

        expect(page).to have_css(".cookie-banner[hidden]", visible: :hidden)
      end
    end
  end

  describe "accepting cookies" do
    it "hides the banner, persists consent, and keeps it hidden after reload", :aggregate_failures do
      clear_cookie_consent

      click_button I18n.t("cookie_consent.accept")
      expect(page).to have_css(".cookie-banner[hidden]", visible: :hidden)

      consent = page.evaluate_script("localStorage.getItem('cookie_consent')")
      expect(consent).to eq("accepted")
      expect(page.evaluate_script("document.cookie")).to include("cookie_consent=accepted")

      visit root_path
      expect(page).to have_css(".cookie-banner[hidden]", visible: :hidden)
    end
  end
end
