# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator picker" do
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
      expect(page).to have_no_css(".indicator")
      expect(page).to have_button(I18n.t("indicator_picker.add_indicator"))
    end

    it "says why a currency pair has no volume indicators to add", :aggregate_failures do
      seed_asset_values(create(:foreign_exchange, symbol: "EURUSD=X"), [2.days.ago.to_date, 1.day.ago.to_date]) { { volume: 0 } }

      visit instrument_path("EURUSD=X")
      volume = find(".indicator-picker-group", text: "Volume", visible: :all)
      expect(volume).to have_text(:all, "We have little or no trading volume for this asset over this period, so these indicators can't be drawn.")
      expect(volume).to have_no_css(".indicator-picker-row", visible: :all)

      visit instrument_path(stock.symbol)
      expect(page).to have_css("[data-abbr='obv']", visible: :all)
      expect(page).to have_no_text(:all, "little or no trading volume")
    end
  end

  context "as an anonymous user with JS", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
    end

    it "says why a volume indicator is missing to a visitor who searches for it", :aggregate_failures do
      seed_asset_values(create(:foreign_exchange, symbol: "EURUSD=X"), [2.days.ago.to_date, 1.day.ago.to_date]) { { volume: 0 } }
      visit instrument_path("EURUSD=X")
      click_button I18n.t("indicator_picker.add_indicator")

      fill_in I18n.t("indicator_picker.search_placeholder"), with: "obv"
      expect(page).to have_text("We have little or no trading volume").and have_no_css(".indicator-picker-row")

      fill_in I18n.t("indicator_picker.search_placeholder"), with: "rsi"
      expect(page).to have_css(".indicator-picker-row", text: "Relative Strength Index").and have_no_text("no trading volume")
    end

    it "adds nothing on Enter in the search field", :aggregate_failures do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      page.execute_script("window.sent = 0; addEventListener('submit', () => window.sent++, true)")
      fill_in(I18n.t("indicator_picker.search_placeholder"), with: "rsi").send_keys(:enter)

      expect(page.evaluate_script("window.sent")).to eq(0)
      expect(page).to have_css(".indicator-picker-dialog[open]").and have_no_css("#indicator_rsi")
    end

    it "adds RSI from the picker" do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_drawn_pane("rsi")
      expect(find_by_id("indicator_rsi")).to have_text("Recent gains against recent losses").and have_link("Read the guide", href: "/articles/rsi-indicator")
    end

    it "adds an indicator from a press on its name, with a button named after it", :aggregate_failures do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      expect(find("[data-abbr='rsi'] button").native.accessible_name).to eq("Add Relative Strength Index (RSI)")

      name = find(".indicator-picker-row-name", text: "Relative Strength Index").native
      page.driver.browser.action.move_to(name).click.perform
      expect(page).to have_drawn_pane("rsi").and have_no_css(".indicator-picker-dialog[open]")
    end

    it "takes no second press while the first indicator is on its way", :aggregate_failures do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      page.execute_script(<<~JS)
        const pressed = () => getComputedStyle(document.querySelector("#picker_add_macd")).pointerEvents
        window.presses = [pressed()]
        addEventListener("turbo:submit-start", () => window.presses.push(pressed()))
      JS
      find("[data-abbr='rsi'] button").click

      expect(page).to have_drawn_pane("rsi")
      expect(page.evaluate_script("window.presses")).to eq(%w[auto none])
    end

    it "explains an indicator that no guide covers, without a link", :aggregate_failures do
      visit instrument_path(stock.symbol, parabolic_sar_enabled: 1)

      within("#indicator_parabolic_sar") do
        expect(page).to have_text("When they change sides, the trend may have turned.")
        expect(page).to have_no_link("Read the guide")
      end
    end

    context "with a French page in the English test browser" do
      it "adds RSI with French controls, its explanation and its French guide" do
        visit "/fr/instruments/#{stock.symbol}"
        click_button I18n.t("indicator_picker.add_indicator", locale: :fr)
        within(".indicator-picker-dialog") do
          find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add", locale: :fr))
        end

        within("#indicator_rsi") do
          french_title = I18n.t("assets.show.rsi.title", locale: :fr)
          expect(page).to have_css("h3", text: /#{Regexp.escape(french_title)}/i)
          expect(page).to have_text("Les hausses récentes face aux baisses récentes").and have_link("Lire le guide", href: "/fr/articles/indicateur-rsi")
        end
      end
    end

    it "is closed on the way back to a page left with it open", :aggregate_failures do
      visit root_path
      page.execute_script("Turbo.visit(arguments[0])", instrument_path(stock.symbol))
      click_button I18n.t("indicator_picker.add_indicator")
      expect(page).to have_css(".indicator-picker-dialog:modal")
      page.go_back
      expect(page).to have_no_css(".indicator-picker-btn")
      page.go_forward
      expect(page).to have_css(".indicator-picker-btn")

      expect(page).to have_no_css(".indicator-picker-dialog[open]")
      click_button I18n.t("indicator_picker.add_indicator")
      expect(page).to have_css(".indicator-picker-dialog:modal")
    end

    it "closes the picker dialog after a successful add", :aggregate_failures do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      expect(page).to have_css(".indicator-picker-dialog[open]")

      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end

      expect(page).to have_drawn_pane("rsi")
      expect(page).to have_no_css(".indicator-picker-dialog[open]")
    end

    it "offers an indicator again once it is off the chart", :aggregate_failures do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      expect(page).to have_drawn_pane("rsi")

      click_button I18n.t("indicator_picker.add_indicator")
      expect(page).to have_css("[data-abbr='rsi'] button:disabled").and have_css("[data-abbr='sma'] button:enabled")
      find("dialog button[aria-label='#{I18n.t('indicator_picker.close')}']").click
      within("#indicator_rsi") { click_button I18n.t("indicator_picker.remove") }
      expect(page).to have_no_css("#indicator_rsi")
      click_button I18n.t("indicator_picker.add_indicator")
      expect(page).to have_css("[data-abbr='rsi'] button:enabled")
    end

    it "does not keep the added indicator across reloads", :aggregate_failures do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_drawn_pane("rsi")

      visit instrument_path(stock.symbol)
      expect(page).to have_no_css("#indicator_rsi")
      expect(UserChartPreference.count).to eq(0)
    end
  end

  context "as a logged-in user", :js do
    before do
      driven_by(:selenium_chrome_headless)
      login_as(user, scope: :user)
      accept_cookie_consent
    end

    let(:user) { create(:user) }

    it "shows the add indicator button, then adds RSI from the picker", :aggregate_failures do
      visit instrument_path(stock.symbol)
      expect(page).to have_button(I18n.t("indicator_picker.add_indicator"))

      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_drawn_pane("rsi")
    end

    it "persists the added indicator across reloads" do
      visit instrument_path(stock.symbol)
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-name='#{I18n.t('assets.show.rsi.title').downcase}']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_drawn_pane("rsi")

      visit instrument_path(stock.symbol)
      expect(page).to have_drawn_pane("rsi")
    end

    it "adds an indicator saved from another tab since the page was opened" do
      visit instrument_path(stock.symbol)
      user.chart_preferences.create!(
        asset_id: stock.id,
        enabled_indicators: [{ "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }]
      )
      click_button I18n.t("indicator_picker.add_indicator")
      within(".indicator-picker-dialog") do
        find("[data-abbr='rsi']").click_button(I18n.t("indicator_picker.add"))
      end
      expect(page).to have_drawn_pane("rsi").and have_css(".indicator", count: 1)
    end

    it "removes an indicator via the pane X button" do
      user.chart_preferences.create!(
        asset_id: stock.id,
        enabled_indicators: [{ "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }]
      )
      visit instrument_path(stock.symbol)
      expect(page).to have_drawn_pane("rsi")

      within("#indicator_rsi") { click_button I18n.t("indicator_picker.remove") }
      expect(page).to have_no_css("#indicator_rsi")
    end

    it "names each indicator chart without a mouse over it, clear of its buttons", :aggregate_failures do
      user.chart_preferences.create!(
        asset_id: stock.id,
        enabled_indicators: [{ "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }]
      )
      visit instrument_path(stock.symbol)

      name = find("#indicator_rsi h3", text: "Relative Strength Index (RSI)")
      expect(find("#indicator_rsi .indicator-actions").rect.x).to be > name.rect.x + name.rect.width
      row = find("#indicator_rsi .indicator-header").rect
      expect(find("#indicator_rsi canvas").rect.y).to be >= row.y + row.height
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
      expect(page).to have_drawn_pane("rsi")

      visit instrument_path(stock2.symbol)
      expect(page).to have_no_css("#indicator_rsi")
    end

    context "with SMA and EMA overlays on the price chart" do
      before do
        seed_asset_values(stock, (4..60).map { |n| n.days.ago.to_date }) { |_date, i| { close: 100.0 + i } }
        user.chart_preferences.create!(
          asset_id: stock.id,
          enabled_indicators: [
            { "kind" => "sma", "position" => 0, "params" => { "periods" => [20] } },
            { "kind" => "ema", "position" => 1, "params" => { "periods" => [20] } }
          ]
        )
        visit instrument_path(stock.symbol)
      end

      it "takes a removed overlay's lines off the chart and keeps the others", :aggregate_failures do
        expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20", "EMA 20")

        within("#indicator_sma") { click_button I18n.t("indicator_picker.remove") }

        expect(page).to have_no_css("#indicator_sma")
        expect(page).to draw_price_chart_datasets("Apple Inc.", "EMA 20")
      end

      it "draws exactly the chosen periods after a period change", :aggregate_failures do
        expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20", "EMA 20")

        within("#indicator_sma") { check("sma_periods[]", option: "50", allow_label_click: true) }
        expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20", "SMA 50", "EMA 20")

        within("#indicator_sma") { uncheck("sma_periods[]", option: "20", allow_label_click: true) }
        expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 50", "EMA 20")
      end
    end

    context "with Pivot Points on an asset whose name starts with PP" do
      let(:ppg) { create(:stock, symbol: "PPG", name: "PPG Industries Inc.", currency: "USD") }

      before do
        seed_asset_values(ppg, (1..30).map { |n| n.days.ago.to_date }) { |_date, i| { close: 100.0 + i } }
        user.chart_preferences.create!(
          asset_id: ppg.id, enabled_indicators: [{ "kind" => "pivot_points", "position" => 0, "params" => {} }]
        )
      end

      it "keeps the price line beside the pivot lines" do
        visit instrument_path(ppg.symbol)

        expect(page).to draw_price_chart_datasets(
          "PPG Industries Inc.", "PP P", "PP R1", "PP R2", "PP R3", "PP S1", "PP S2", "PP S3"
        )
      end
    end
  end
end
