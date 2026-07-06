# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment Simulation Category Filter", type: :feature, js: true do
  let!(:stock1) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let!(:stock2) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }
  let!(:crypto1) { create(:crypto, symbol: "BTC", name: "Bitcoin") }
  let!(:crypto2) { create(:crypto, symbol: "ETH", name: "Ethereum") }
  let!(:index1) { create(:index, symbol: "^GSPC", name: "S&P 500") }

  let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

  before do
    # Create some stock values for valid simulations
    create(:stock_value, asset: stock1, date: 2.months.ago, close: 150.0)
    create(:stock_value, asset: stock2, date: 2.months.ago, close: 300.0)
    login_as(pro_user, scope: :user)
  end

  describe "category pills rendering" do
    it "displays all category pills with All active by default", :aggregate_failures do
      visit investment_simulations_path

      expect(page).to have_css(".category-pills")
      expect(page).to have_button("All")
      expect(page).to have_button("Stocks")
      expect(page).to have_button("Crypto")
      expect(page).to have_button("Indices")

      within(".category-pills") do
        expect(page).to have_css("button.category-pill-active", text: "All")
      end
    end
  end

  describe "category filtering" do
    it "filters selects per pill and restores the full list on All", :aggregate_failures, :js do
      visit investment_simulations_path

      click_button "Stocks"
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
      expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
      expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "S&P 500")
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Microsoft Corp.")

      click_button "Crypto"
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Bitcoin")
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Ethereum")
      expect(page).not_to have_selector("select[name='comparison_asset_symbol'] option", text: "Apple Inc.")
      expect(page).not_to have_selector("select[name='comparison_asset_symbol'] option", text: "Microsoft Corp.")
      expect(page).not_to have_selector("select[name='comparison_asset_symbol'] option", text: "S&P 500")

      within(".category-pills") { click_button "Stocks" }
      within(".category-pills") { click_button "All" }
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Ethereum")
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "S&P 500")
    end
  end

  describe "active pill state" do
    context "when clicking different category pills" do
      it "updates active state", :js do
        visit investment_simulations_path

        # Click Stocks pill
        click_button "Stocks"

        within(".category-pills") do
          expect(page).to have_css("button.category-pill-active", text: "Stocks")
          expect(page).not_to have_css("button.category-pill-active", text: "All")
        end

        # Click Crypto pill
        click_button "Crypto"

        within(".category-pills") do
          expect(page).to have_css("button.category-pill-active", text: "Crypto")
          expect(page).not_to have_css("button.category-pill-active", text: "Stocks")
        end
      end
    end
  end

  describe "selection preserved or reset when category changes" do
    it "preserves the selection within the new category, resets it once filtered out", :aggregate_failures, :js do
      visit investment_simulations_path

      select "Apple Inc.", from: "asset_symbol"

      click_button "Stocks"
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
      expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
      expect(find("select[name='asset_symbol']").value).to eq("AAPL")

      click_button "Crypto"
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
      expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
      expect(find("select[name='asset_symbol']").value).to eq("")
    end
  end

  describe "comparison select — no exclusion of main asset" do
    it "never filters the comparison select based on the main selection", :aggregate_failures, :js do
      visit investment_simulations_path

      select "Apple Inc.", from: "asset_symbol"
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Apple Inc.")
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Microsoft Corp.")

      select "Microsoft Corp.", from: "asset_symbol"
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Apple Inc.")
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Microsoft Corp.")

      click_button "Stocks"
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
      expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Microsoft Corp.")
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Apple Inc.")
      expect(page).not_to have_selector("select[name='comparison_asset_symbol'] option", text: "Bitcoin")
    end
  end

  describe "filtered assets are selectable" do
    it "allows selecting a filtered stock from the main dropdown", :js do
      visit investment_simulations_path

      # Filter to stocks
      within(".category-pills") do
        click_button "Stocks"
      end

      # Wait for Turbo Frame to update
      expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
      expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")

      # Should be able to select a stock
      select "Apple Inc.", from: "asset_symbol"
      main_select = find("select[name='asset_symbol']")
      expect(main_select.value).to eq("AAPL")
    end
  end
end
