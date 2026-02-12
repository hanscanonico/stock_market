# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks Index", type: :system do
  before do
    driven_by(:rack_test)
  end

  describe "table layout" do
    it "displays stocks in a table with correct columns" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.", category: :stock)
      create(:stock_value, stock: stock, date: Date.current, open: 150.0, close: 155.0)

      visit stocks_path

      expect(page).to have_css(".stocks-table")
      expect(page).to have_css("th", text: "Symbol")
      expect(page).to have_css("th", text: "Name")
      expect(page).to have_css("th", text: "Category")
      expect(page).to have_css("th", text: "Price")
      expect(page).to have_css("th", text: "Daily Change")
    end

    it "displays stock data in table rows" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.", category: :stock)
      create(:stock_value, stock: stock, date: Date.current, open: 150.0, close: 155.0)

      visit stocks_path

      expect(page).to have_link("AAPL", href: stock_path(stock))
      expect(page).to have_text("Apple Inc.")
      expect(page).to have_css(".badge-stock", text: "Stocks")
    end

    it "displays price and daily change" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.")
      create(:stock_value, stock: stock, date: Date.current, open: 150.0, close: 155.0)

      visit stocks_path

      expect(page).to have_text("$155.00")
      expect(page).to have_css(".positive", text: "+3.33%")
    end

    it "displays negative daily change in red" do
      stock = create(:stock, symbol: "AAPL", name: "Apple Inc.")
      create(:stock_value, stock: stock, date: Date.current, open: 150.0, close: 145.0)

      visit stocks_path

      expect(page).to have_css(".negative", text: "-3.33%")
    end

    it "displays placeholder when no stock values exist" do
      create(:stock, symbol: "AAPL", name: "Apple Inc.")

      visit stocks_path

      within "tr", text: "AAPL" do
        expect(page).to have_css(".text-muted", text: "—", count: 2) # Price and change placeholders
      end
    end
  end

  describe "category pills" do
    it "displays all category pills" do
      create(:stock, category: :stock)
      create(:stock, category: :crypto)

      visit stocks_path

      expect(page).to have_css(".category-pills")
      expect(page).to have_link("All")
      expect(page).to have_link("Stocks")
      expect(page).to have_link("Crypto")
    end

    it "marks 'All' pill as active by default" do
      visit stocks_path

      within(".category-pills") do
        expect(page).to have_css(".category-pill-active", text: "All")
      end
    end

    it "filters stocks by category when pill is clicked" do
      create(:stock, symbol: "AAPL", category: :stock)
      create(:stock, symbol: "BTC", category: :crypto)

      visit stocks_path
      click_link "Crypto"

      expect(page).to have_text("BTC")
      expect(page).not_to have_text("AAPL")
      expect(page).to have_css(".category-pill-active", text: "Crypto")
    end
  end

  describe "search and category filtering" do
    it "combines search with category filter" do
      create(:stock, symbol: "AAPL", name: "Apple", category: :stock)
      create(:stock, symbol: "APPL.X", name: "Apple Token", category: :crypto)
      create(:stock, symbol: "MSFT", name: "Microsoft", category: :stock)

      visit stocks_path

      within(".category-pills") do
        click_link "Stocks"
      end

      fill_in "search", with: "apple"
      click_button "Search"

      expect(page).to have_text("AAPL")
      expect(page).not_to have_text("APPL.X")
      expect(page).not_to have_text("MSFT")
    end

    it "preserves category when searching" do
      create(:stock, symbol: "BTC", name: "Bitcoin", category: :crypto)

      visit stocks_path
      click_link "Crypto"

      fill_in "search", with: "bitcoin"
      click_button "Search"

      expect(page).to have_css(".category-pill-active", text: "Crypto")
      expect(page).to have_text("BTC")
    end

    it "preserves search when changing category" do
      create(:stock, symbol: "AAPL", name: "Apple", category: :stock)
      create(:stock, symbol: "APPL.X", name: "Apple Token", category: :crypto)

      visit stocks_path

      fill_in "search", with: "apple"
      click_button "Search"

      click_link "Crypto"

      expect(page).to have_field("search", with: "apple")
      expect(page).to have_text("APPL.X")
      expect(page).not_to have_text("AAPL")
    end
  end

  describe "empty state" do
    it "displays empty state when no stocks match search" do
      create(:stock, symbol: "AAPL", name: "Apple")

      visit stocks_path

      fill_in "search", with: "xyz123"
      click_button "Search"

      expect(page).to have_css(".empty-state")
      expect(page).to have_text("No stocks found")
      expect(page).to have_text('No stocks match your search "xyz123"')
      expect(page).to have_link("Show all stocks")
    end

    it "displays empty state when no stocks in category" do
      create(:stock, symbol: "AAPL", category: :stock)

      visit stocks_path
      click_link "Crypto"

      expect(page).to have_css(".empty-state")
      expect(page).to have_text("No stocks found")
      expect(page).to have_text("No stocks match the Crypto category")
    end

    it "displays empty state for combined search and category with no matches" do
      create(:stock, symbol: "AAPL", name: "Apple", category: :stock)

      visit stocks_path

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
      30.times { |i| create(:stock, symbol: "TEST#{i}", name: "Test #{i}", category: :stock) }

      visit stocks_path

      within(".category-pills") do
        click_link "Stocks"
      end

      fill_in "search", with: "test"
      click_button "Search"

      # Click to page 2
      click_link "2"

      expect(page).to have_field("search", with: "test")
      expect(page).to have_css(".category-pill-active", text: "Stocks")
    end
  end
end
