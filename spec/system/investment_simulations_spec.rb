# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment Simulations" do
  before do
    driven_by(:rack_test)
    create(:stock)
  end

  describe "simulation limit notice for guests" do
    context "when below the daily limit" do
      it "shows remaining count and a sign-up CTA link" do
        visit investment_simulations_path

        expect(page).to have_text(
          I18n.t("investment_simulations.form.remaining", count: Entitlement::GUEST_DAILY_SIMULATIONS)
        )
        expect(page).to have_link(
          I18n.t("investment_simulations.form.sign_up_cta"),
          href: new_user_registration_path
        )
      end
    end

    context "when the daily limit is reached" do
      before do
        cookie_val = { count: Entitlement::GUEST_DAILY_SIMULATIONS, date: Date.current.to_s }.to_json
        page.driver.browser.set_cookie(
          "investment_simulation_count=#{CGI.escape(cookie_val)}"
        )
      end

      it "shows the limit-reached message with a sign-up link" do
        visit investment_simulations_path

        expect(page).to have_text(
          I18n.t("investment_simulations.form.limit_reached", limit: Entitlement::GUEST_DAILY_SIMULATIONS)
        )
        expect(page).to have_link(
          I18n.t("investment_simulations.form.sign_up_link"),
          href: new_user_registration_path
        )
      end

      it "disables the Calculate button" do
        visit investment_simulations_path

        expect(page).to have_button(
          I18n.t("investment_simulations.form.calculate"), disabled: true
        )
      end

      it "does not show the remaining count CTA" do
        visit investment_simulations_path

        expect(page).to have_no_link(I18n.t("investment_simulations.form.sign_up_cta"))
      end
    end
  end

  describe "error messages" do
    let(:stock) { create(:stock) }

    context "when asset is selected but no amount is chosen" do
      it "shows a no_amount error message" do
        visit investment_simulations_path(asset_symbol: stock.symbol, start_date: 1.month.ago.to_date.to_s)

        expect(page).to have_css(".alert-error")
        expect(page).to have_text(I18n.t("investment_simulations.errors.no_amount"))
      end
    end

    context "when start date is missing" do
      it "shows a no_start_date error message" do
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100)

        expect(page).to have_css(".alert-error")
        expect(page).to have_text(I18n.t("investment_simulations.errors.no_start_date"))
      end
    end

    context "when start date is after end date" do
      it "shows a start_after_end error message" do
        visit investment_simulations_path(
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 1.month.from_now.to_date.to_s,
          end_date: 1.month.ago.to_date.to_s
        )

        expect(page).to have_css(".alert-error")
        expect(page).to have_text(I18n.t("investment_simulations.errors.start_after_end"))
      end
    end

    context "when asset has no price data" do
      it "shows a no_data error message" do
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: 1.month.ago.to_date.to_s)

        expect(page).to have_css(".alert-error")
        expect(page).to have_text(I18n.t("investment_simulations.errors.no_data"))
      end
    end

    context "on fresh page load" do
      it "shows no error message" do
        visit investment_simulations_path

        expect(page).to have_no_css(".alert-error")
      end
    end
  end

  describe "a comparison asset with no price in the period" do
    let(:stock) { create(:stock, name: "Main Corp") }
    let(:comparison) { create(:stock, name: "Late Listing Corp") }

    before do
      create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 100.0)
      create(:stock_value, asset: stock, date: Date.new(2024, 4, 15), close: 110.0)
      create(:stock_value, asset: comparison, date: Date.new(2024, 6, 3), close: 50.0)
    end

    it "shows the main results without a comparison section" do
      visit investment_simulations_path(asset_symbol: stock.symbol, comparison_asset_symbol: comparison.symbol,
                                        amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")

      expect(page).to have_css(".simulation-results-card", text: "Main Corp")
      expect(page).to have_no_text(I18n.t("investment_simulations.results.comparison_heading"))
      expect(page).to have_no_css(".alert-error")
    end
  end

  describe "simulation limit notice for signed-in users" do
    it "does not show any limit notice" do
      user = create(:user, confirmed_at: Time.current)
      login_as(user, scope: :user)

      visit investment_simulations_path

      expect(page).to have_no_css(".simulation-limit-notice")
    end
  end
end
