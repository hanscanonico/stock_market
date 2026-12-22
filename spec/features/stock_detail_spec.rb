# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock Detail View" do
  let(:stock) { create(:stock, name: "Apple Inc.", symbol: "AAPL") }
  let!(:stock_value1) { create(:stock_value, asset: stock, date: 3.days.ago, open: 100.0, high: 105.0, low: 95.0, close: 102.0) }
  let!(:stock_value2) { create(:stock_value, asset: stock, date: 2.days.ago, open: 102.0, high: 108.0, low: 100.0, close: 107.0) }
  let!(:stock_value3) { create(:stock_value, asset: stock, date: 1.day.ago, open: 107.0, high: 115.0, low: 105.0, close: 112.0, volume: 1_234_567) }
  let(:free_user) { create(:user, confirmed_at: Time.current) }
  let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

  describe "viewing stock details" do
    it "displays stock name and symbol" do
      visit instrument_path(stock)

      expect(page).to have_text("Apple Inc.")
      expect(page).to have_text("AAPL")
    end

    it "displays data point count" do
      visit instrument_path(stock)

      expect(page).to have_text("Data Points")
      expect(page).to have_text("3")
    end

    it "has back to stocks link" do
      visit instrument_path(stock)

      expect(page).to have_link("← Back to Assets", href: instruments_path)
    end

    it "displays chart container" do
      visit instrument_path(stock)

      expect(page).to have_css("[data-controller='stock-chart']")
    end

    def figures(card) = find(".stat-card", text: card).all(".stat-item").map { |item| item.text.squish }

    it "displays the newest bar in the latest data card" do
      visit instrument_path(stock)

      expect(figures("Latest Data")).to eq(["Date: #{stock_value3.date.iso8601}", "Open: $107.00", "High: $115.00",
                                            "Low: $105.00", "Close: $112.00", "Volume: 1,234,567"])
    end

    it "displays the change over the whole period in the price statistics card" do
      visit instrument_path(stock)

      expect(figures("Price Statistics"))
        .to eq(["First Price: $102.00", "Last Price: $112.00", "Change: $10.00", "% Change: 9.80%"])
    end
  end

  describe "date filtering" do
    it "displays date filter form" do
      visit instrument_path(stock)

      expect(page).to have_field("start_date")
      expect(page).to have_field("end_date")
      expect(page).to have_button("Apply")
    end

    it "displays quick select buttons" do
      login_as(free_user, scope: :user)
      visit instrument_path(stock)

      expect(page).to have_text("Quick Select:")
      expect(page).to have_button("1M")
      expect(page).to have_button("3M")
      expect(page).to have_button("YTD")
      expect(page).to have_button("All")
    end

    it "filters data by date range" do
      visit instrument_path(stock, start_date: 2.days.ago.to_date, end_date: 1.day.ago.to_date)

      expect(page).to have_text("2")
    end
  end

  describe "currency selector" do
    context "when FX pairs are available for the asset's currency" do
      let!(:fx_pair) do
        create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
      end

      before do
        login_as(pro_user, scope: :user)
        create(:stock_value, asset: fx_pair, date: 3.days.ago.to_date, close: 1.1, open: 1.09, high: 1.11, low: 1.08)
      end

      it "displays the display currency selector" do
        visit instrument_path(stock)
        expect(page).to have_field("display_currency")
      end

      it "pre-selects the asset's native currency by default" do
        visit instrument_path(stock)
        expect(page).to have_select("display_currency", selected: "$ USD")
      end

      it "shows reachable currencies in the dropdown" do
        visit instrument_path(stock)
        expect(page).to have_select("display_currency", with_options: ["€ EUR"])
      end
    end

    context "when no FX pairs are available" do
      it "does not display the currency selector" do
        visit instrument_path(stock)
        expect(page).to have_no_field("display_currency")
      end
    end
  end

  describe "stock comparison" do
    let(:comparison_stock) { create(:stock, name: "Microsoft Corp.", symbol: "MSFT") }
    let!(:comparison_value1) { create(:stock_value, asset: comparison_stock, date: 3.days.ago, open: 200.0, high: 210.0, low: 190.0, close: 205.0) }
    let!(:comparison_value2) { create(:stock_value, asset: comparison_stock, date: 2.days.ago, open: 205.0, high: 220.0, low: 200.0, close: 215.0) }
    let!(:comparison_value3) { create(:stock_value, asset: comparison_stock, date: 1.day.ago, open: 215.0, high: 230.0, low: 210.0, close: 225.0) }

    before { login_as(free_user, scope: :user) }

    it "displays comparison dropdown" do
      visit instrument_path(stock)

      expect(page).to have_field("compare_with")
    end

    context "when comparing stocks" do
      it "displays comparison stats" do
        visit instrument_path(stock, compare_with: comparison_stock.symbol)

        expect(page).to have_text("Comparison:")
        expect(page).to have_text("AAPL")
        expect(page).to have_text("MSFT")
      end
    end

    it "displays performance difference" do
      visit instrument_path(stock, compare_with: comparison_stock.symbol)

      expect(page).to have_text("Performance Difference:")
      expect(page).to have_no_text("Current Price Difference:")
    end
  end
end
