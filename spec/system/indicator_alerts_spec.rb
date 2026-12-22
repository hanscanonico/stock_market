# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator Alerts", :js do
  let(:user) { create(:user) }
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    login_as(user, scope: :user)
    accept_cookie_consent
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

  describe "saving after failed saves" do
    let(:missing_operand) { I18n.t("activerecord.errors.models.indicator_alert.attributes.base.missing_right_branch") }
    let(:blank_comparator) { "#{I18n.t('activerecord.attributes.indicator_alert.comparator')} #{I18n.t('errors.messages.blank')}" }

    # Turbo scrolls a rendered response to the top, smoothly (html scroll-behavior), so a click mid-scroll misses.
    def wait_for_scroll_to_top
      page.document.synchronize do
        raise Capybara::ExpectationNotMet, "page still scrolling" if page.evaluate_script("window.scrollY").positive?
      end
    end

    it "shows only the latest errors each time, then creates the alert", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css(".ts-control", text: "AAPL")
      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      select "50", from: "indicator_alert[period]"
      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      click_button I18n.t("alerts.form.save")

      expect(page).to have_css(".alert-error", text: missing_operand)
      expect(page).to have_css(".ts-control", text: "AAPL")
      wait_for_scroll_to_top

      select I18n.t("alerts.form.select_comparator"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "100.5"
      click_button I18n.t("alerts.form.save")

      expect(page).to have_css(".alert-error", text: blank_comparator)
      expect(page).to have_no_css(".alert-error", text: missing_operand)
      expect(page).to have_css(".ts-control", text: "AAPL")
      expect(page).to have_select("indicator_alert[period]", selected: "50")
      expect(page).to have_field("indicator_alert[threshold]", with: "100.5")
      wait_for_scroll_to_top

      click_button I18n.t("categories.stock")
      expect(page).to have_css(".category-pill-active", text: I18n.t("categories.stock"))
      choose I18n.t("alerts.form.another_series")
      expect(page).to have_select("indicator_alert[compare_kind]")
      choose I18n.t("alerts.form.fixed_value")
      expect(page).to have_field("indicator_alert[threshold]", with: "100.5")

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("EMA")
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
      expect(page).to have_text(I18n.t("gates.alerts_signup"))
      expect(page).to have_no_link(I18n.t("alerts.index.new_alert"))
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

      expect(page).to have_text(I18n.t("activerecord.errors.models.indicator_alert.attributes.base.alert_quota_exceeded", limit: Entitlement::FREE_ACTIVE_ALERTS))
    end
  end
end
