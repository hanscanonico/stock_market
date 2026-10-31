# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Saved Screeners", type: :system, js: true do
  let(:user) { create(:user, :pro) }
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before do
    20.times do |i|
      create(:stock_value, asset: stock, date: (25 - i).days.ago, close: 100.0 + (i * 2.0))
    end
    login_as(user, scope: :user)
    visit root_path
    # Dismiss the cookie consent overlay so it doesn't intercept clicks
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  describe "saving a screen from the results panel" do
    it "creates the screen and lists it with the daily-email badge" do
      visit screeners_path

      select I18n.t("assets.show.rsi.title"), from: "indicator_kind"
      expect(page).to have_select("period")
      select "14", from: "period"
      select I18n.t("alerts.comparators.is_above"), from: "comparator"
      fill_in "threshold", with: "1"
      click_button I18n.t("screener.form.scan")

      expect(page).to have_text(I18n.t("screener.results.title"))
      fill_in "saved_screener[name]", with: "Momentum watch"
      click_button I18n.t("saved_screeners.form.save")

      expect(page).to have_current_path(saved_screeners_path)
      expect(page).to have_text("Momentum watch")
      expect(page).to have_css(".badge-warning", text: /#{I18n.t('saved_screeners.daily_email_badge')}/i)
    end
  end

  describe "managing saved screens" do
    let!(:screener) { create(:saved_screener, :notifying, user: user, name: "Oversold watch") }

    it "toggles the email and active state, then deletes", :aggregate_failures do
      visit saved_screeners_path

      expect(page).to have_css(".badge-warning", text: /#{I18n.t('saved_screeners.daily_email_badge')}/i)
      click_button I18n.t("saved_screeners.actions.disable_email")
      expect(page).to have_button(I18n.t("saved_screeners.actions.enable_email"))
      expect(page).not_to have_css(".badge-warning", text: /#{I18n.t('saved_screeners.daily_email_badge')}/i)

      click_button I18n.t("saved_screeners.actions.pause")
      expect(page).to have_css(".badge-info")

      accept_confirm do
        click_button I18n.t("saved_screeners.actions.delete")
      end
      expect(page).to have_text(I18n.t("saved_screeners.index.empty"))
    end
  end

  describe "running a saved screen" do
    let!(:screener) do
      create(:saved_screener, user: user, name: "Oversold watch",
                              comparator: "is_above", threshold: 1)
    end

    it "offers rename and delete instead of the create form", :aggregate_failures do
      visit saved_screeners_path
      click_link I18n.t("saved_screeners.actions.run_now")

      expect(page).to have_text(I18n.t("screener.results.title"))
      expect(page).to have_no_field("saved_screener[name]", placeholder: I18n.t("saved_screeners.form.name_placeholder"))

      fill_in "saved_screener[name]", with: "Momentum watch"
      click_button I18n.t("saved_screeners.form.rename")
      expect(page).to have_text(I18n.t("saved_screeners.flash.renamed"))
      expect(screener.reload.name).to eq("Momentum watch")

      accept_confirm do
        click_button I18n.t("saved_screeners.actions.delete")
      end
      expect(page).to have_text(I18n.t("saved_screeners.flash.deleted"))
      expect(page).to have_field("saved_screener[name]", placeholder: I18n.t("saved_screeners.form.name_placeholder"))
    end
  end

  describe "free user at the saved-screen quota" do
    let(:user) { create(:user) }
    let!(:screener) { create(:saved_screener, user: user, name: "My only screen") }

    it "shows the upgrade gate instead of the save form after a scan" do
      visit screeners_path(indicator_kind: "rsi", period: 14, output: "value",
                           comparator: "is_above", threshold: "1")

      expect(page).to have_text(I18n.t("gates.saved_screener_limit"))
      expect(page).to have_no_button(I18n.t("saved_screeners.form.save"))
    end

    it "shows the Pro email gate on the list, linking to pricing" do
      visit saved_screeners_path

      expect(page).to have_no_button(I18n.t("saved_screeners.actions.disable_email"))
      click_link I18n.t("saved_screeners.notify_pro_gate")
      expect(page).to have_current_path(new_subscription_path)
    end
  end
end
