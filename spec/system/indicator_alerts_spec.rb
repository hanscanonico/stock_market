# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator Alerts", type: :system, js: true do
  let(:user) { create(:user) }
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    login_as(user, scope: :user)
    visit root_path
    # Dismiss the cookie consent overlay so it doesn't intercept clicks
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  describe "creating a single-metric alert (EMA)" do
    it "redirects to the index and shows the new alert" do
      visit new_indicator_alert_path(asset_id: stock.id)

      # Asset turbo frame loads asynchronously
      expect(page).to have_css("select[name='indicator_alert[asset_id]']", wait: 5)

      select "EMA", from: "indicator_alert[indicator_kind]"
      expect(page).to have_select("indicator_alert[period]", wait: 3)
      select "50", from: "indicator_alert[period]"

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "100"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("EMA")
    end
  end

  describe "creating a multi-metric alert (MACD)" do
    it "shows the metric picker and creates the alert" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']", wait: 5)

      select "MACD", from: "indicator_alert[indicator_kind]"
      expect(page).to have_select("indicator_alert[output]", wait: 3)

      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "0"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("MACD")
    end
  end

  describe "alert index actions" do
    let!(:alert) { create(:indicator_alert, user: user, asset: stock) }

    it "toggles an alert between active and paused" do
      visit indicator_alerts_path

      # badge-success = active, badge-info = paused
      expect(page).to have_css(".badge-success")

      click_button I18n.t("alerts.actions.pause")

      expect(page).to have_css(".badge-info")
    end

    it "deletes an alert" do
      visit indicator_alerts_path

      accept_confirm do
        click_button I18n.t("alerts.actions.delete")
      end

      expect(page).to have_text(I18n.t("alerts.index.empty"))
    end
  end

  describe "guest visitor" do
    before do
      Capybara.reset_sessions!
      visit indicator_alerts_path
    end

    it "sees the Alerts nav link" do
      within ".navbar-nav" do
        expect(page).to have_link(I18n.t("nav.alerts"))
      end
    end

    it "shows the signup CTA" do
      expect(page).to have_content(I18n.t("gates.alerts_signup"))
    end

    it "does not show the New Alert button" do
      expect(page).not_to have_link(I18n.t("alerts.index.new_alert"))
    end
  end

  describe "free quota enforcement" do
    before { create(:indicator_alert, user: user, asset: stock) }

    it "blocks a second active alert for a free user" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']", wait: 5)

      select "EMA", from: "indicator_alert[indicator_kind]"
      expect(page).to have_select("indicator_alert[period]", wait: 3)
      select "50", from: "indicator_alert[period]"
      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "200"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_text(I18n.t("activerecord.errors.models.indicator_alert.attributes.base.alert_quota_exceeded", limit: IndicatorAlert::FREE_ALERT_LIMIT))
    end
  end
end
