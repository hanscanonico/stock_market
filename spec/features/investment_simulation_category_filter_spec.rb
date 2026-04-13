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
    it "displays all category pills plus 'All' pill" do
      visit investment_simulations_path

      expect(page).to have_css(".category-pills")
      expect(page).to have_button("All")
      expect(page).to have_button("Stocks")
      expect(page).to have_button("Crypto")
      expect(page).to have_button("Indices")
    end

    it "marks 'All' pill as active by default" do
      visit investment_simulations_path

      within(".category-pills") do
        expect(page).to have_css("button.category-pill-active", text: "All")
      end
    end
  end

  describe "category filtering" do
    context "when Stocks pill is clicked" do
      it "filters main select to show only stocks", :js do
        visit investment_simulations_path

        click_button "Stocks"

        # Wait for Turbo Frame to update
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
        expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
        expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "S&P 500")
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "Microsoft Corp.")
      end
    end

    context "when Crypto pill is clicked" do
      it "filters comparison select to show only crypto", :js do
        visit investment_simulations_path

        click_button "Crypto"

        # Wait for Turbo Frame to update
        expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Bitcoin")
        expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Ethereum")
        expect(page).not_to have_selector("select[name='comparison_asset_symbol'] option", text: "Apple Inc.")
        expect(page).not_to have_selector("select[name='comparison_asset_symbol'] option", text: "Microsoft Corp.")
        expect(page).not_to have_selector("select[name='comparison_asset_symbol'] option", text: "S&P 500")
      end
    end

    context "when All pill is clicked after filtering" do
      it "restores full asset list", :js do
        visit investment_simulations_path

        # Filter to stocks first
        within(".category-pills") do
          click_button "Stocks"
        end

        # Then click All
        within(".category-pills") do
          click_button "All"
        end

        # Wait for Turbo Frame to restore full list
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "Ethereum")
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "S&P 500")
      end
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

  describe "selection reset when filtered out" do
    context "when selected asset doesn't belong to new category" do
      it "resets main selection", :js do
        visit investment_simulations_path

        # Select a stock
        select "Apple Inc.", from: "asset_symbol"

        # Filter to crypto (which excludes the selected stock)
        click_button "Crypto"

        # Wait for Turbo Frame to update (Bitcoin appears, Apple disappears)
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
        expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
        main_select = find("select[name='asset_symbol']")
        expect(main_select.value).to eq("")
      end
    end

    context "when selected asset belongs to new category" do
      it "preserves selection", :js do
        visit investment_simulations_path

        # Select a stock
        select "Apple Inc.", from: "asset_symbol"

        # Filter to stocks (which includes the selected stock)
        click_button "Stocks"

        # Wait for Turbo Frame to update (Apple stays, crypto is gone)
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
        expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")
        main_select = find("select[name='asset_symbol']")
        expect(main_select.value).to eq("AAPL")
      end
    end
  end

  describe "comparison select — no exclusion of main asset" do
    it "comparison select includes the same asset as main select", :js do
      visit investment_simulations_path

      # Select Apple in main select
      select "Apple Inc.", from: "asset_symbol"

      # Comparison select still includes Apple (no client-side exclusion)
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Apple Inc.")
      expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Microsoft Corp.")
    end

    context "when main selection changes" do
      it "does not update comparison select options", :js do
        visit investment_simulations_path

        # Select Apple in main select
        select "Apple Inc.", from: "asset_symbol"

        # Select Microsoft in main select
        select "Microsoft Corp.", from: "asset_symbol"

        # Comparison select is unchanged — still shows all assets (server-side, no auto-update)
        expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Apple Inc.")
        expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Microsoft Corp.")
      end
    end

    context "when filtering by category" do
      it "filters both selects to the category without excluding main asset", :js do
        visit investment_simulations_path

        # Select Apple in main select
        select "Apple Inc.", from: "asset_symbol"

        # Filter to stocks
        click_button "Stocks"

        # Wait for Turbo Frame to update
        expect(page).to have_selector("select[name='asset_symbol'] option", text: "Apple Inc.")
        expect(page).not_to have_selector("select[name='asset_symbol'] option", text: "Bitcoin")

        # Comparison shows all stocks including Apple (no exclusion)
        expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Microsoft Corp.")
        expect(page).to have_selector("select[name='comparison_asset_symbol'] option", text: "Apple Inc.")
        expect(page).not_to have_selector("select[name='comparison_asset_symbol'] option", text: "Bitcoin")
      end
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
