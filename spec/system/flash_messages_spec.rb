# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Flash messages" do
  before { driven_by(:rack_test) }

  let(:user) { create(:user) }

  it "announces a notice politely" do
    visit new_user_session_path
    fill_in "user_email", with: user.email
    fill_in "user_password", with: user.password
    click_button I18n.t("devise.sessions.new.sign_in_button")

    expect(page).to have_css('.alert-success[role="status"][aria-live="polite"]',
                             text: I18n.t("devise.sessions.signed_in"))
  end

  it "announces an error assertively" do
    visit new_user_session_path
    fill_in "user_email", with: user.email
    fill_in "user_password", with: "wrong-password"
    click_button I18n.t("devise.sessions.new.sign_in_button")

    expect(page).to have_css('.alert-error[role="alert"]',
                             text: I18n.t("devise.failure.invalid", authentication_keys: "email"))
  end

  context "with a browser", :js do
    before { driven_by(:selenium_chrome_headless) }

    def sign_in_with(password)
      fill_in "user_email", with: user.email
      fill_in "user_password", with: password
      click_button I18n.t("devise.sessions.new.sign_in_button")
    end

    def read_a_guide_and_come_back
      wait_for_turbo { find("nav.navbar a[href='#{articles_path}']").click }
      expect(page).to have_current_path(articles_path)
      wait_for_turbo { page.go_back }
    end

    it "does not repeat a notice on the way back to the page", :aggregate_failures do
      visit new_user_session_path
      sign_in_with(user.password)
      expect(page).to have_css(".alert-success", text: I18n.t("devise.sessions.signed_in"))
      signed_in_at = page.current_path

      read_a_guide_and_come_back

      expect(page).to have_current_path(signed_in_at)
      expect(page).to have_no_css(".alert-success")
    end

    it "does not repeat an error on the way back to the page", :aggregate_failures do
      visit edit_user_registration_path
      expect(page).to have_css(".alert-error", text: I18n.t("devise.failure.unauthenticated"))

      read_a_guide_and_come_back

      expect(page).to have_current_path(new_user_session_path)
      expect(page).to have_no_css(".alert-error")
    end

    it "keeps a notice through a new simulation, and does not repeat it on the way back", :aggregate_failures do
      stub_const("Entitlement::GUEST_DAILY_SIMULATIONS", 0)
      seed_asset_values(create(:stock, symbol: "AAPL"), [Date.new(2024, 3, 1), Date.new(2024, 4, 15)]) { { close: 100.0 } }
      visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")
      sign_in_with(user.password)
      expect(page).to have_css(".simulation-results-card")

      fill_in "amount", with: "250"
      wait_for_turbo { click_button "Calculate" }
      expect(page).to have_current_path(/amount=250/)
      expect(page).to have_css(".alert-success", text: I18n.t("devise.sessions.signed_in"))
      wait_for_turbo { page.go_back }

      expect(page).to have_current_path(/amount=100/)
      expect(page).to have_no_css(".alert-success")
    end
  end
end
