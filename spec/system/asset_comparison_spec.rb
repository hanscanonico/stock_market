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

      expect(find(".stat-item", text: "% Change:")).to have_text("% Change: 0.00%", normalize_ws: true)
      within("#comparison_card") do
        figures = all(".comparison-item, .comparison-stat-item").map { |item| item.text.squish }
        expect(figures).to eq(["Apple Inc. +0.00%", "Microsoft Corp. +0.00%", "Performance Difference: +0.00%"])
        expect(page).to have_no_css(".negative")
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
