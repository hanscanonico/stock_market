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

      expect(page).to have_css(".assets-table")
      expect(page).to have_css("th", text: "Symbol")
      expect(page).to have_css("th", text: "Name")
      expect(page).to have_css("th", text: "Category")
      expect(page).to have_css("th", text: "Price")
      expect(page).to have_css("th", text: "Daily change")
    end

    it "displays stock data in table rows" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.")
      create(:stock_value, asset: stock, date: Date.current, open: 150.0, close: 155.0)

      visit instruments_path

      expect(page).to have_link("AAPL", href: instrument_path(stock))
      expect(page).to have_text("Apple Inc.")
      expect(page).to have_css(".badge-stock", text: "Stocks")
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
          expect(page).to have_css(".text-muted", text: "—", count: 2) # Price and change placeholders
        end
      end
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
    it "combines search with category filter" do
      create(:stock, symbol: "AAPL", name: "Apple")
      create(:crypto, symbol: "APPL.X", name: "Apple Token")
      create(:stock, symbol: "MSFT", name: "Microsoft")

      visit instruments_path

      within(".category-pills") do
        click_link "Stocks"
      end

      fill_in "search", with: "apple"
      click_button "Search"

      expect(page).to have_text("AAPL")
      expect(page).to have_no_text("APPL.X")
      expect(page).to have_no_text("MSFT")
    end

    context "when searching" do
      it "preserves category" do
        create(:crypto, symbol: "BTC", name: "Bitcoin")

        visit instruments_path
        click_link "Crypto"

        fill_in "search", with: "bitcoin"
        click_button "Search"

        expect(page).to have_css(".category-pill-active", text: "Crypto")
        expect(page).to have_text("BTC")
      end
    end

    context "when changing category" do
      it "preserves search" do
        create(:stock, symbol: "AAPL", name: "Apple")
        create(:crypto, symbol: "APPL.X", name: "Apple Token")

        visit instruments_path

        fill_in "search", with: "apple"
        click_button "Search"

        click_link "Crypto"

        expect(page).to have_field("search", with: "apple")
        expect(page).to have_text("APPL.X")
        expect(page).to have_no_text("AAPL")
      end
    end
  end

  describe "empty state" do
    context "when no stocks match search" do
      it "displays empty state" do
        create(:stock, symbol: "AAPL", name: "Apple")

        visit instruments_path

        fill_in "search", with: "xyz123"
        click_button "Search"

        expect(page).to have_css(".empty-state")
        expect(page).to have_text("No assets found")
        expect(page).to have_text('No assets match your search "xyz123"')
        expect(page).to have_link("Show all assets")
      end
    end

    context "when no stocks in category" do
      it "displays empty state" do
        create(:stock, symbol: "AAPL")

        visit instruments_path
        click_link "Crypto"

        expect(page).to have_css(".empty-state")
        expect(page).to have_text("No assets found")
        expect(page).to have_text("No assets match the Crypto category")
      end
    end

    it "displays empty state for combined search and category with no matches" do
      create(:stock, symbol: "AAPL", name: "Apple")

      visit instruments_path

      within(".category-pills") do
        click_link "Stocks"
      end

      fill_in "search", with: "bitcoin"
      click_button "Search"

      expect(page).to have_css(".empty-state")
      expect(page).to have_text('your search "bitcoin" in Stocks')
    end
  end

  describe "pagination" do
    it "preserves search and category through pagination" do
      30.times { |i| create(:stock, symbol: "TEST#{i}", name: "Test #{i}") }

      visit instruments_path

      within(".category-pills") do
        click_link "Stocks"
      end

      fill_in "search", with: "test"
      click_button "Search"

      click_link "2"

      expect(page).to have_field("search", with: "test")
      expect(page).to have_css(".category-pill-active", text: "Stocks")
    end
  end
end
