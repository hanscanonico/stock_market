# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset Comparison" do
  before do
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

  describe "comparison card" do
    let(:free_user) { create(:user, confirmed_at: Time.current) }

    before { login_as(free_user, scope: :user) }

    context "with an active comparison" do
      it "does NOT show the price difference row" do
        visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)

        within("#comparison_card") do
          expect(page).to have_no_text(I18n.t("assets.show.comparison.price_difference"))
        end
      end
    end

    it "shows each asset's change and the difference" do
      Assets::Value.find_by!(asset: stock, date: 1.day.ago.to_date).update!(close: 180.0, high: 181.0)

      visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)

      within("#comparison_card") do
        figures = all(".comparison-item, .comparison-stat-item").map { |item| item.text.squish }
        expect(figures).to eq(["Apple Inc. +20.00%", "Microsoft Corp. +6.67%", "Performance Difference: +13.33%"])
      end
    end

    it "gives no minus sign to a fall too small to show", :aggregate_failures do
      Assets::Value.find_by!(asset: stock, date: 1.day.ago.to_date).update!(close: 149.995, low: 148.0)
      Assets::Value.find_by!(asset: comparison_stock, date: 1.day.ago.to_date).update!(close: 300.0, low: 298.0)

      visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)

      expect(find(".stat-item", text: "% Change:")).to have_css("dd.unchanged", text: "0.00%")
      within("#comparison_card") do
        figures = all(".comparison-item, .comparison-stat-item").map { |item| item.text.squish }
        expect(figures).to eq(["Apple Inc. 0.00%", "Microsoft Corp. 0.00%", "Performance Difference: 0.00%"])
        expect(page).to have_no_css(".negative, .positive")
      end
    end

    it "rounds a half up in the statistics as on the card", :aggregate_failures do
      Assets::Value.find_by!(asset: stock, date: 3.days.ago.to_date).update!(close: 200.0, high: 200.0)
      Assets::Value.find_by!(asset: stock, date: 1.day.ago.to_date).update!(close: 202.01, high: 203.0)

      visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)

      expect(find(".stat-item", text: "% Change:")).to have_text("% Change: 1.01%", normalize_ws: true)
      expect(find_by_id("comparison_card")).to have_text("Apple Inc. +1.01%", normalize_ws: true)
    end

    it "names the first and last day compared" do
      visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)

      first_day, last_day = [3.days.ago, 1.day.ago].map { |time| I18n.l(time.to_date, format: :session) }
      expect(page).to have_css("#comparison_card", text: "From #{first_day} to #{last_day}")
    end

    it "says which asset did better in the language of the page" do
      Assets::Value.find_by!(asset: stock, date: 1.day.ago.to_date).update!(close: 180.0, high: 181.0)

      visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol, locale: :fr)

      within("#comparison_card") do
        expect(page).to have_text("Apple Inc. a fait mieux que Microsoft Corp., " \
                                  "avec 13.33 points de pourcentage d'écart")
      end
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

    def card_lines
      all("#comparison_card .comparison-item, #comparison_card .comparison-stat-item").map { |item| item.text.squish }
    end

    def drawn_against(symbol, main: "^TNX")
      visit chart_instrument_path(symbol: main, compare_with: symbol)
      JSON.parse(page.text)["datasets"].map { |set| set["data"].map { |value| value.to_f.round(2) } }
    end

    it "gives each rate and the gap between them, not a performance", :aggregate_failures do
      visit instrument_path(symbol: "^TNX", compare_with: "^IRX", range: "all")

      expect(card_lines).to eq(["US 10 Year Treasury 5.01% +3.38 pt since Jan 3, 2022",
                                "US 3 Month Treasury 4.33% +4.28 pt since Jan 3, 2022",
                                "Jan 3, 2022 +1.58 pt", "Dec 22, 2026 +0.68 pt"])
      expect(find_by_id("comparison_card")).to have_text("Gap: US 10 Year Treasury − US 3 Month Treasury")
      expect(page).to have_no_text("outperformed")
    end

    it "starts from the first day asked for, in French too" do
      visit instrument_path(symbol: "^TNX", compare_with: "^IRX", start_date: "2024-01-01", locale: :fr)

      expect(card_lines).to eq(["Taux américain à 10 ans 5.01% +1.10 pt depuis le 3 janvier 2024",
                                "Taux américain à 3 mois 4.33% -0.90 pt depuis le 3 janvier 2024",
                                "3 janvier 2024 -1.32 pt", "22 décembre 2026 +0.68 pt"])
    end

    it "draws both at their own level, on an axis in percent", :aggregate_failures do
      visit instrument_path(symbol: "^TNX", compare_with: "^IRX")
      expect(page).to have_css(".chart-title", text: "^TNX vs ^IRX, rates in %")

      expect(drawn_against("^IRX")).to eq([[1.63, 3.91, 5.01], [0.05, 5.23, 4.33]])
    end

    it "still compares a stock and a rate by their change", :aggregate_failures do
      seed_asset_values(create(:stock, symbol: "KO"), days) { |_, i| { close: [100, 150, 200][i] } }
      visit instrument_path(symbol: "KO", compare_with: "^TNX")

      expect(page).to have_css(".chart-title", text: "change in %")
      expect(card_lines.last).to start_with("Performance Difference:")
      expect(drawn_against("^TNX", main: "KO")).to eq([[0, 50, 100], [0, 139.88, 207.36]])
    end

    it "still compares a rate and a stock by their change", :aggregate_failures do
      seed_asset_values(create(:stock, symbol: "KO"), days) { |_, i| { close: [100, 150, 200][i] } }
      visit instrument_path(symbol: "^TNX", compare_with: "KO")

      expect(page).to have_css(".chart-title", text: "change in %")
      expect(card_lines.last).to start_with("Performance Difference:")
      expect(drawn_against("KO")).to eq([[0, 139.88, 207.36], [0, 50, 100]])
    end
  end

  describe "currency selector" do
    let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

    before { login_as(pro_user, scope: :user) }

    context "when comparing two USD assets with no shared FX pairs" do
      it "hides the currency selector" do
        visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)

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

        expect(page).to have_select(:display_currency)
        within("select#display_currency, select[name='display_currency']") do
          expect(page).to have_text("EUR")
          expect(page).to have_text("USD")
        end
      end

      it "shows the native currencies option selected by default" do
        visit instrument_path(symbol: stock.symbol, compare_with: comparison_stock.symbol)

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
