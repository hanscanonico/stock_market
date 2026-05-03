# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Cookie Consent", type: :feature, js: true do
  # The capybara.rb before hook sets localStorage cookie_consent to 'accepted'
  # before each js: true example. We need to clear it to test the banner.
  def clear_cookie_consent
    page.execute_script("localStorage.removeItem('cookie_consent')")
    visit current_path
  end

  describe "banner display" do
    context "with no consent stored" do
      it "shows the banner" do
        visit root_path
        clear_cookie_consent

        expect(page).to have_css(".cookie-banner:not([hidden])")
      end
    end

    context "with consent already accepted" do
      it "hides the banner" do
        visit root_path
        # consent is pre-set by capybara.rb before hook

        expect(page).to have_css(".cookie-banner[hidden]", visible: :hidden)
      end
    end
  end

  describe "accepting cookies" do
    it "hides the banner after clicking accept" do
      visit root_path
      clear_cookie_consent

      click_button I18n.t("cookie_consent.accept")

      expect(page).to have_css(".cookie-banner[hidden]", visible: :hidden)
    end

    it "persists consent to localStorage" do
      visit root_path
      clear_cookie_consent

      click_button I18n.t("cookie_consent.accept")

      consent = page.evaluate_script("localStorage.getItem('cookie_consent')")
      expect(consent).to eq("accepted")
    end

    it "keeps banner dismissed on page reload after accepting" do
      visit root_path
      clear_cookie_consent
      click_button I18n.t("cookie_consent.accept")

      visit root_path

      expect(page).to have_css(".cookie-banner[hidden]", visible: :hidden)
    end
  end
end
