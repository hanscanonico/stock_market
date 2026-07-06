# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Cookie Consent", type: :feature, js: true do
  # The capybara.rb before hook visits "/" and only then sets localStorage
  # cookie_consent to 'accepted', so that first page already rendered with
  # the banner controller reading no consent. A fresh visit is needed for
  # any assertion that depends on consent already being set at load time.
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

      visit root_path
      expect(page).to have_css(".cookie-banner[hidden]", visible: :hidden)
    end
  end
end
