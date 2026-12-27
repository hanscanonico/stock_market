# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks Index" do
  before do
    driven_by(:rack_test)
  end

  describe "table layout" do
    it "displays stocks in a table with correct columns" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.")
      create(:stock_value, asset: stock, date: Date.current, open: 150.0, close: 155.0)

      visit instruments_path

      expect(all(".assets-table thead th").map(&:text)).to match(["Name", start_with("Price Close"), "1 day", "1 year", "Money traded"])
    end

    it "displays stock data in table rows" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.")
      create(:stock_value, asset: stock, date: Date.current, open: 150.0, close: 155.0)

      visit instruments_path

      expect(page).to have_link("AAPL", href: instrument_path(stock))
      expect(page).to have_text("Apple Inc.")
    end

    it "displays price and daily change" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.")
      create(:stock_value, asset: stock, date: Date.current - 1, close: 150.0)
      create(:stock_value, asset: stock, date: Date.current, open: 156.0, close: 155.0)

      visit instruments_path

      expect(page).to have_text("$155.00")
      expect(page).to have_css(".positive", text: "▲ +3.33%")
    end

    it "displays negative daily change in red" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.")
      create(:stock_value, asset: stock, date: Date.current - 1, close: 150.0)
      create(:stock_value, asset: stock, date: Date.current, open: 144.0, close: 145.0)

      visit instruments_path

      expect(page).to have_css(".negative", text: "▼ -3.33%")
    end

    context "when no stock values exist" do
      it "displays placeholder" do
        create(:stock, symbol: "AAPL", name: "Apple Inc.")

        visit instruments_path

        within "tr", text: "AAPL" do
          expect(page).to have_css(".text-muted", text: "—", count: 4) # price, day, year and money
        end
      end
    end
  end

  describe "the money traded" do
    before do
      seed_asset_values(create(:stock, symbol: "KO", currency: "USD"), [Date.current]) { { close: 60, volume: 25_000_000 } }
      seed_asset_values(create(:stock, symbol: "MC.PA", currency: "EUR"), [Date.current]) { { close: 500, volume: 0 } }
      seed_asset_values(create(:index, symbol: "^GSPC"), [Date.current]) { { close: 7_000, volume: 9_000_000 } }
    end

    def money(symbol) = page.find(:xpath, "//tr[contains(., '#{symbol}')]/td[@class='asset-table-money']").text

    it "is in the currency of each asset, short, and left out of an index", :aggregate_failures do
      visit instruments_path
      expect([money("KO"), money("MC.PA"), money("^GSPC")]).to eq(["$1.50B", "—", "—"])
      visit "/fr/instruments"
      expect(money("KO")).to eq("1,50 Md $")

      visit instruments_path(category: "index")
      expect(page).to have_css(".asset-table-row", text: "^GSPC").and have_no_css(".asset-table-money")
    end
  end

  describe "category pills" do
    it "displays all category pills" do
      create(:stock)
      create(:stock)

      visit instruments_path

      expect(page).to have_css(".category-pills")
      expect(page).to have_link("All")
      expect(page).to have_link("Stocks")
      expect(page).to have_link("Crypto")
      expect(page).to have_link("ETFs")
    end

    it "marks 'All' pill as active by default" do
      visit instruments_path

      within(".category-pills") do
        expect(page).to have_css(".category-pill-active", text: "All")
      end
    end

    context "when pill is clicked" do
      it "filters stocks by category" do
        create(:stock, symbol: "AAPL")
        create(:crypto, symbol: "BTC")

        visit instruments_path
        click_link "Crypto"

        expect(page).to have_text("BTC")
        expect(page).to have_no_text("AAPL")
        expect(page).to have_css(".category-pill-active", text: "Crypto")
      end
    end
  end

  describe "search and category filtering" do
    it "keeps the search from one category to another", :aggregate_failures do
      create(:stock, symbol: "AAPL", name: "Apple")
      create(:crypto, symbol: "APPL.X", name: "Apple Token")
      create(:stock, symbol: "MSFT", name: "Microsoft")
      visit instruments_path(search: "apple")
      expect(page).to have_text("AAPL").and have_text("APPL.X").and have_no_text("MSFT")

      click_link "Crypto"
      expect(page).to have_css("h1", text: "1 result for “apple”").and have_css(".category-pill-active", text: "Crypto")
      expect(page).to have_text("APPL.X").and have_no_text("AAPL")
    end
  end

  describe "empty state" do
    before { create(:stock, symbol: "AAPL", name: "Apple") }

    it "leads from a search that finds nothing back to every asset", :aggregate_failures do
      visit instruments_path(search: "xyz123")
      expect(page).to have_css("h1", text: "No results for “xyz123”").and have_no_css(".list-orders")

      click_link "Show all assets"
      expect(page).to have_link("AAPL")
    end

    it "names the category without assets" do
      visit instruments_path
      click_link "Crypto"

      expect(page).to have_css(".empty-state", text: "No assets match the Crypto category")
    end
  end

  describe "pagination" do
    before { 25.times { |i| create(:stock, symbol: "TEST#{i}", name: "Test #{i}") } }

    it "keeps the search and the category on the next page", :aggregate_failures do
      5.times { |i| create(:stock, symbol: "MORE#{i}", name: "Test more #{i}") }
      visit instruments_path(category: "stock", search: "test")
      click_link "2"

      expect(page).to have_css("tbody tr", count: 5).and have_css("h1", text: "30 results for “test”")
      expect(page).to have_css(".category-pill-active", text: "Stocks")
    end

    it "offers other sizes of page once a list is longer than the smallest", :aggregate_failures do
      visit instruments_path
      expect(page).to have_css("tbody tr", count: 25).and have_no_select("items")

      create(:stock, symbol: "MORE")
      visit instruments_path
      expect(page).to have_select("items", options: %w[25 50 100])

      visit instruments_path(items: 50)
      expect(page).to have_css("tbody tr", count: 26).and have_select("items", selected: "50")
      visit instruments_path(items: 200)
      expect(page).to have_select("items", selected: "100")
      visit instruments_path(items: 20, page: 2)
      expect(page).to have_css("tbody tr", count: 6)
    end
  end
end
