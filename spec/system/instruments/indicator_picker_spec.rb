# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator picker", type: :system do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    3.times do |i|
      create(:stock_value, asset: stock, date: (3 - i).days.ago.to_date,
                           close: 150.0 + i, open: 149.0 + i, high: 151.0 + i, low: 148.0 + i)
    end
  end

  context "as an anonymous user" do
    before { driven_by(:rack_test) }

    it "shows the price chart with no indicator panes, and the add indicator button", :aggregate_failures do
      visit instrument_path(stock.symbol)
      expect(page).to have_css(".chart-body canvas")
      expect(page).not_to have_css(".indicator-pane:not([hidden])")
      expect(page).to have_button(I18n.t("indicator_picker.add_indicator"))
    end
  end

  context "as an anonymous user with JS", js: true do
    before do
      driven_by(:selenium_chrome_headless)
      visit "/"
      page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    end

    it "adds RSI from the picker" do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_css(".rsi-pane:not([hidden])")
    end

    it "closes the picker dialog after a successful add", :aggregate_failures do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      expect(page).to have_css(".indicator-picker-dialog[open]")

      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end

      expect(page).to have_css(".rsi-pane:not([hidden])")
      expect(page).not_to have_css(".indicator-picker-dialog[open]")
    end

    it "does not keep the added indicator across reloads", :aggregate_failures do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_css(".rsi-pane:not([hidden])")

      visit instrument_path(stock.symbol)
      expect(page).not_to have_css(".rsi-pane:not([hidden])")
      expect(UserChartPreference.count).to eq(0)
    end
  end

  context "as a logged-in user", js: true do
    before { driven_by(:selenium_chrome_headless) }

    let(:user) { create(:user) }

    before do
      login_as(user, scope: :user)
      visit "/"
      page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    end

    it "shows the add indicator button, then adds RSI from the picker", :aggregate_failures do
      visit instrument_path(stock.symbol)
      expect(page).to have_button(I18n.t("indicator_picker.add_indicator"))

      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_css(".rsi-pane:not([hidden])")
    end

    it "persists the added indicator across reloads" do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-name='#{I18n.t('assets.show.rsi.title').downcase}']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_css(".rsi-pane:not([hidden])")

      visit instrument_path(stock.symbol)
      expect(page).to have_css(".rsi-pane:not([hidden])")
    end

    it "removes an indicator via the pane X button" do
      user.chart_preferences.create!(
        asset_id: stock.id,
        enabled_indicators: [{ "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }]
      )
      visit instrument_path(stock.symbol)
      expect(page).to have_css(".rsi-pane:not([hidden])")

      find(".rsi-pane").hover
      find(".rsi-pane .pane-remove-btn").click
      expect(page).not_to have_css(".rsi-pane:not([hidden])")
    end

    it "uses different preferences per asset" do
      stock2 = create(:stock, symbol: "MSFT", name: "Microsoft")
      create(:stock_value, asset: stock2, date: 1.day.ago.to_date,
                           close: 300.0, open: 299.0, high: 301.0, low: 298.0)

      user.chart_preferences.create!(
        asset_id: stock.id,
        enabled_indicators: [{ "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }]
      )

      visit instrument_path(stock.symbol)
      expect(page).to have_css(".rsi-pane:not([hidden])")

      visit instrument_path(stock2.symbol)
      expect(page).not_to have_css(".rsi-pane:not([hidden])")
    end
  end
end
