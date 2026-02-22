# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment Simulations", type: :system do
  before do
    driven_by(:rack_test)
    create(:stock)
  end

  describe "simulation limit notice for guests" do
    context "when below the daily limit" do
      it "shows remaining count and a sign-up CTA link" do
        visit investment_simulations_path

        expect(page).to have_text(
          I18n.t("investment_simulations.form.remaining", count: Ability::DAILY_SIMULATION_LIMIT)
        )
        expect(page).to have_link(
          I18n.t("investment_simulations.form.sign_up_cta"),
          href: new_user_registration_path
        )
      end
    end

    context "when the daily limit is reached" do
      before do
        cookie_val = { count: Ability::DAILY_SIMULATION_LIMIT, date: Date.current.to_s }.to_json
        page.driver.browser.set_cookie(
          "investment_simulation_count=#{CGI.escape(cookie_val)}"
        )
      end

      it "shows the limit-reached message with a sign-up link" do
        visit investment_simulations_path

        expect(page).to have_text(
          I18n.t("investment_simulations.form.limit_reached", limit: Ability::DAILY_SIMULATION_LIMIT)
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

        expect(page).not_to have_link(I18n.t("investment_simulations.form.sign_up_cta"))
      end
    end
  end

  describe "simulation limit notice for signed-in users" do
    it "does not show any limit notice" do
      user = create(:user, confirmed_at: Time.current)
      login_as(user, scope: :user)

      visit investment_simulations_path

      expect(page).not_to have_css(".simulation-limit-notice")
    end
  end
end
