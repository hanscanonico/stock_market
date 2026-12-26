# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset Comparison" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Date.new(2026, 12, 24))
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)
    create(:stock_value, asset: comparison_stock, date: 3.days.ago.to_date, close: 300.0, open: 299.0, high: 301.0, low: 298.0)
    create(:stock_value, asset: comparison_stock, date: 2.days.ago.to_date, close: 310.0, open: 309.0, high: 311.0, low: 308.0)
    create(:stock_value, asset: comparison_stock, date: 1.day.ago.to_date, close: 320.0, open: 319.0, high: 321.0, low: 318.0)
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:comparison_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.", currency: "USD") }

  describe "the sentence under the chart" do
    def caption_with(stock_close, other_close, **)
      { stock => stock_close, comparison_stock => other_close }.each do |asset, close|
        Assets::Value.find_by!(asset: asset, date: 1.day.ago.to_date).update!(close: close, high: 400, low: 100)
      end
      visit instrument_path(symbol: "AAPL", compare_with: "MSFT", **)
      find_by_id("chart_caption").text.squish
    end

    it "says which did better, by how much and between which days" do
      expect(caption_with(180.0, 320.0)).to eq(
        "From Dec 21, 2026 to Dec 23, 2026, Apple Inc. outperformed Microsoft Corp. by 13.33 percentage points: " \
        "+20.00% against +6.67%. Daily closes, adjusted for dividends and splits."
      )
    end

    it "names the other one first after it did better" do
      expect(caption_with(150.0, 320.0)).to include("Microsoft Corp. outperformed Apple Inc. by 6.67 percentage points")
    end

    it "is in the language of the page" do
      expect(caption_with(180.0, 320.0, locale: :fr)).to start_with(
        "Du 21 décembre 2026 au 23 décembre 2026, Apple Inc. a fait mieux que Microsoft Corp., " \
        "avec 13,33 points de pourcentage d'écart : +20,00 % contre +6,67 %."
      )
    end

    it "names no winner for a gap too small to show, and gives it no minus sign" do
      expect(caption_with(149.995, 300.0)).to start_with(
        "From Dec 21, 2026 to Dec 23, 2026, Apple Inc. and Microsoft Corp. both changed by 0.00%."
      )
    end

    it "rounds a half up" do
      Assets::Value.find_by!(asset: stock, date: 3.days.ago.to_date).update!(close: 200.0, high: 200.0)

      expect(caption_with(202.01, 300.0)).to include("+1.01% against 0.00%")
    end
  end

  describe "the returns of each period" do
    before do
      days = [Date.new(2025, 12, 24), Date.new(2026, 12, 17)]
      seed_asset_values(stock, days) { |_, i| { close: [128, 125][i] } }
      seed_asset_values(comparison_stock, days) { |_, i| { close: [400, 256][i] } }
    end

    it "are those of both, each after its symbol", :aggregate_failures do
      visit instrument_path(symbol: "AAPL", compare_with: "MSFT")

      expect(find_by_id("return_1y").text.squish).to eq("1Y AAPL +25.00% MSFT -20.00%")
      expect(find_by_id("return_1w").text.squish).to eq("1W AAPL +28.00% MSFT +25.00%")
      expect(find("#return_1w .positive", match: :first)).to have_text("+28.00%")
      expect(page).to have_no_css("[id^=live_return_]")
    end

    it "say which mark is whose, and up to which day they count", :aggregate_failures do
      seed_asset_values(stock, [Date.new(2026, 12, 24)]) { { close: 400 } }
      visit instrument_path(symbol: "AAPL", compare_with: "MSFT")
      expect(find(".returns-note").text.squish).to eq("AAPL MSFT As of Dec 23, 2026, the last close they share.")

      visit instrument_path(symbol: "AAPL", compare_with: "MSFT", locale: :fr)
      expect(find(".returns-note").text.squish).to eq("AAPL MSFT Au 23 décembre 2026, dernière clôture commune.")
    end

    it "open the chart on their period, still compared" do
      visit instrument_path(symbol: "AAPL", compare_with: "MSFT")
      click_link "return_1w"

      expect(find_by_id("chart_caption")).to have_text("From Dec 17, 2026 to Dec 23, 2026, Apple Inc. outperformed Microsoft Corp.")
    end
  end

  describe "two interest rates" do
    let(:ten_years) { create(:interest_rate, symbol: "^TNX", name: "US 10 Year Treasury") }
    let(:three_months) { create(:interest_rate, symbol: "^IRX", name: "US 3 Month Treasury") }
    let(:days) { [Date.new(2022, 1, 3), Date.new(2024, 1, 3), Date.new(2026, 12, 22)] }

    before do
      seed_asset_values(ten_years, days) { |_, i| { close: [1.63, 3.91, 5.01][i] } }
      seed_asset_values(three_months, days) { |_, i| { close: [0.05, 5.23, 4.33][i] } }
    end

    def caption = find_by_id("chart_caption").text.squish

    def drawn_against(symbol, main: "^TNX")
      visit chart_instrument_path(symbol: main, compare_with: symbol)
      JSON.parse(page.text)["datasets"].map { |set| set["data"].map { |value| value.to_f.round(2) } }
    end

    it "gives each rate and the gap between them, not a performance" do
      visit instrument_path(symbol: "^TNX", compare_with: "^IRX", range: "all")

      expect(caption).to eq("From Jan 3, 2022 to Dec 22, 2026, US 10 Year Treasury went from 1.63% to 5.01% and " \
                            "US 3 Month Treasury from 0.05% to 4.33%. The gap between them went from +1.58 pt to +0.68 pt. " \
                            "Daily closes.")
    end

    it "gives the change of each in points" do
      seed_asset_values(ten_years, [Date.new(2026, 12, 17)]) { { close: 5.11 } }
      seed_asset_values(three_months, [Date.new(2026, 12, 17)]) { { close: 4.13 } }
      visit instrument_path(symbol: "^TNX", compare_with: "^IRX")

      expect(find_by_id("return_1w").text.squish).to eq("1W ^TNX -0.10 pt ^IRX +0.20 pt")
    end

    it "starts from the first day asked for, in French too" do
      visit instrument_path(symbol: "^TNX", compare_with: "^IRX", start_date: "2024-01-01", locale: :fr)

      expect(caption).to start_with(
        "Du 3 janvier 2024 au 22 décembre 2026, Taux américain à 10 ans : de 3,91 % à 5,01 %, et " \
        "Taux américain à 3 mois : de 5,23 % à 4,33 %. L'écart entre les deux est passé de -1,32 pt à +0,68 pt."
      )
    end

    it "draws both at their own level, on an axis in percent", :aggregate_failures do
      visit instrument_path(symbol: "^TNX", compare_with: "^IRX")
      expect(page).to have_css(".panel-title", text: "^TNX vs ^IRX, rates in %")

      expect(drawn_against("^IRX")).to eq([[1.63, 3.91, 5.01], [0.05, 5.23, 4.33]])
    end

    it "still compares a stock and a rate by their change", :aggregate_failures do
      seed_asset_values(create(:stock, symbol: "KO", name: "Coca-Cola"), days) { |_, i| { close: [100, 150, 200][i] } }
      visit instrument_path(symbol: "KO", compare_with: "^TNX", range: "all")

      expect(page).to have_css(".panel-title", text: "change in %")
      expect(caption).to include("Coca-Cola changed by +100.00% and US 10 Year Treasury by +207.36%.")
      expect(drawn_against("^TNX", main: "KO")).to eq([[0, 50, 100], [0, 139.88, 207.36]])
    end

    it "still compares a rate and a stock by their change", :aggregate_failures do
      seed_asset_values(create(:stock, symbol: "KO", name: "Coca-Cola"), days) { |_, i| { close: [100, 150, 200][i] } }
      visit instrument_path(symbol: "^TNX", compare_with: "KO", range: "all")

      expect(page).to have_css(".panel-title", text: "change in %")
      expect(caption).to include("US 10 Year Treasury changed by +207.36% and Coca-Cola by +100.00%.")
      expect(drawn_against("KO")).to eq([[0, 139.88, 207.36], [0, 50, 100]])
    end
  end

  describe "the button beside the title" do
    it "stops the comparison and keeps the rest of the page as it was", :aggregate_failures do
      visit instrument_path(symbol: "AAPL", compare_with: "MSFT", comparison_mode: 1, range: "all")
      click_link "Stop comparing with MSFT"

      expect(page).to have_current_path(instrument_path("AAPL", range: "all"))
      expect(page).to have_no_css("[aria-label='Stop comparing with MSFT']")
      expect(find_by_id("chart_caption")).to have_text("From $150.00")
    end

    it "leaves the keyboard on the way to compare again", :js do
      driven_by(:selenium_chrome_headless)
      visit instrument_path(symbol: "AAPL", compare_with: "MSFT")
      wait_for_turbo { find("[aria-label='Stop comparing with MSFT']").send_keys(:enter) }

      expect(page).to have_css(".chart-actions button:focus", text: "Compare")
    end
  end

  context "with two instruments that share no day" do
    it "shows the first alone, at its current price", :aggregate_failures do
      seed_asset_values(stock, [Date.new(2026, 12, 14)]) { { close: 125 } }
      seed_asset_values(create(:stock, symbol: "NEW"), [Date.new(2020, 1, 6), Date.new(2020, 1, 7)])
      visit instrument_path(symbol: "AAPL", compare_with: "NEW", range: "all")

      expect(page).to have_css(".panel-title", text: "Price chart")
      expect(find_by_id("live_return_1w")).to have_text("+28.00%")
      expect(page).to have_no_css(".returns-note")
      expect(page).to have_link("Stop comparing with NEW")
    end
  end

  describe "currency selector" do
    let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

    before { login_as(pro_user, scope: :user) }

    context "when comparing two USD assets with no shared FX pairs" do
      it "hides the currency selector" do
        visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)
        open_chart_settings

        expect(page).to have_no_select(:display_currency)
      end
    end

    context "when comparing two USD assets that share EUR as a common FX pair" do
      before do
        eur_pair = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
        [3, 2, 1].each do |n|
          create(:stock_value, asset: eur_pair, date: n.days.ago.to_date,
                               close: 1.1, open: 1.1, high: 1.11, low: 1.09)
        end
      end

      it "shows the currency selector with common currencies only" do
        visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)
        open_chart_settings

        expect(page).to have_select(:display_currency)
        within("select#display_currency, select[name='display_currency']") do
          expect(page).to have_text("EUR")
          expect(page).to have_text("USD")
        end
      end

      it "shows the native currencies option selected by default" do
        visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)
        open_chart_settings

        expect(page).to have_select(:display_currency,
                                    selected: I18n.t("assets.show.date_filter.native_currencies"))
      end
    end

    context "when no comparison is active" do
      it "shows full currency selector for the main asset" do
        eur_pair = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
        jpy_pair = create(:foreign_exchange, base_currency: "USD", quote_currency: "JPY")
        [3, 2, 1].each do |n|
          create(:stock_value, asset: eur_pair, date: n.days.ago.to_date,
                               close: 1.1, open: 1.1, high: 1.11, low: 1.09)
          create(:stock_value, asset: jpy_pair, date: n.days.ago.to_date,
                               close: 150.0, open: 150.0, high: 151.0, low: 149.0)
        end

        visit instrument_path(symbol: stock.symbol)
        open_chart_settings

        expect(page).to have_select(:display_currency)
        within("select#display_currency, select[name='display_currency']") do
          expect(page).to have_text("EUR")
          expect(page).to have_text("JPY")
          expect(page).to have_text("USD")
        end
      end
    end
  end
end
