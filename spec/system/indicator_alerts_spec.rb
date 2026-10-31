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
      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_select("indicator_alert[period]")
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

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

      select I18n.t("assets.show.macd.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_select("indicator_alert[output]")

      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "0"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("MACD")
    end
  end

  describe "the indicator picker" do
    it "groups all 48 indicators under their categories, by full name", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")
      expect(page).to have_css("select[name='indicator_alert[indicator_kind]'] optgroup[label='#{I18n.t('indicator_groups.volume')}']")
      expect(page).to have_css("select[name='indicator_alert[indicator_kind]'] option[value]:not([value=''])", count: 48)
      expect(page).to have_select("indicator_alert[indicator_kind]", with_options: [I18n.t("assets.show.klinger.title")])
    end

    it "lists Price first in the comparison picker only" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")
      choose I18n.t("alerts.form.another_series")

      compare_options = all("select[name='indicator_alert[compare_kind]'] option[value]:not([value=''])", visible: :all)
      expect(compare_options.first[:value]).to eq("price")
      expect(page).to have_no_css("select[name='indicator_alert[indicator_kind]'] option[value='price']", visible: :all)
    end

    it "creates an alert on an indicator that was not reachable before" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

      select I18n.t("assets.show.adx.title"), from: "indicator_alert[indicator_kind]"
      select "14", from: "indicator_alert[period]"
      select I18n.t("alerts.metrics.plus_di"), from: "indicator_alert[output]"
      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "25"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("ADX (14) #{I18n.t('alerts.metrics.plus_di')}")
    end

    it "does not offer the lagging Chikou line" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

      select I18n.t("assets.show.ichimoku.title"), from: "indicator_alert[indicator_kind]"

      expect(page).to have_select("indicator_alert[output]", with_options: [I18n.t("alerts.metrics.tenkan")])
      expect(page).to have_no_select("indicator_alert[output]", with_options: [I18n.t("alerts.metrics.chikou")])
    end
  end

  describe "alert index actions" do
    let!(:alert) { create(:indicator_alert, user: user, asset: stock) }

    it "toggles an alert paused, then deletes it", :aggregate_failures do
      visit indicator_alerts_path

      # badge-success = active, badge-info = paused
      expect(page).to have_css(".badge-success")

      click_button I18n.t("alerts.actions.pause")
      expect(page).to have_css(".badge-info")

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

    it "sees the signup CTA and Alerts nav link but no New Alert button", :aggregate_failures do
      within ".navbar-nav" do
        expect(page).to have_link(I18n.t("nav.alerts"))
      end
      expect(page).to have_content(I18n.t("gates.alerts_signup"))
      expect(page).not_to have_link(I18n.t("alerts.index.new_alert"))
    end
  end

  describe "free quota enforcement" do
    before { create(:indicator_alert, user: user, asset: stock) }

    it "blocks a second active alert for a free user" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_select("indicator_alert[period]")
      select "50", from: "indicator_alert[period]"
      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "200"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_text(I18n.t("activerecord.errors.models.indicator_alert.attributes.base.alert_quota_exceeded", limit: IndicatorAlert::FREE_ALERT_LIMIT))
    end
  end
end
