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

    it "shows the price chart only with no indicator panes visible" do
      visit instrument_path(stock.symbol)
      expect(page).to have_css(".chart-body canvas")
      expect(page).not_to have_css(".indicator-pane:not([hidden])")
    end

    it "shows a sign-in link instead of the add indicator button" do
      visit instrument_path(stock.symbol)
      expect(page).to have_link(I18n.t("indicator_picker.sign_in_to_add"))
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

    it "shows the add indicator button" do
      visit instrument_path(stock.symbol)
      expect(page).to have_button(I18n.t("indicator_picker.add_indicator"))
    end

    it "adds RSI from picker and the pane appears" do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_css(".rsi-pane:not([hidden])", wait: 5)
    end

    it "persists the added indicator across reloads" do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-name='#{I18n.t('assets.show.rsi.title').downcase}']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_css(".rsi-pane:not([hidden])", wait: 5)

      visit instrument_path(stock.symbol)
      expect(page).to have_css(".rsi-pane:not([hidden])", wait: 5)
    end

    it "removes an indicator via the pane X button" do
      user.chart_preferences.create!(
        asset_id: stock.id,
        enabled_indicators: [{ "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }]
      )
      visit instrument_path(stock.symbol)
      expect(page).to have_css(".rsi-pane:not([hidden])", wait: 5)

      find(".rsi-pane").hover
      find(".rsi-pane .pane-remove-btn").click
      expect(page).not_to have_css(".rsi-pane:not([hidden])", wait: 5)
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
      expect(page).to have_css(".rsi-pane:not([hidden])", wait: 5)

      visit instrument_path(stock2.symbol)
      expect(page).not_to have_css(".rsi-pane:not([hidden])")
    end
  end
end
