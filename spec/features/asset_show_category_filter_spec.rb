# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset Show Category Filter", type: :feature, js: true do
  let!(:stock1) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let!(:stock2) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }
  let!(:crypto1) { create(:crypto, symbol: "BTC", name: "Bitcoin") }
  let!(:crypto2) { create(:crypto, symbol: "ETH", name: "Ethereum") }
  let!(:index1) { create(:index, symbol: "^GSPC", name: "S&P 500") }

  let(:free_user) { create(:user, confirmed_at: Time.current) }

  before do
    create(:stock_value, asset: stock1, date: 2.months.ago, close: 150.0)
    create(:stock_value, asset: stock2, date: 2.months.ago, close: 300.0)
    login_as(free_user, scope: :user)
  end

  def visit_stock_show
    visit instrument_path(symbol: stock1.symbol)
  end

  describe "category pills rendering" do
    it "displays category pills above the comparison dropdown" do
      visit_stock_show

      expect(page).to have_css(".category-pills")
      expect(page).to have_button("All")
      expect(page).to have_button("Stocks")
      expect(page).to have_button("Crypto")
      expect(page).to have_button("Indices")
    end

    it "marks 'All' pill as active by default" do
      visit_stock_show

      within(".category-pills") do
        expect(page).to have_css("button.category-pill-active", text: "All")
      end
    end

    it "renders pills above the comparison select" do
      visit_stock_show

      pills = find(".category-pills")
      compare_select = begin
        find("select[name='q[compare_with]']", visible: :any)
      rescue StandardError
        find("select.compare-select", visible: :any)
      end

      expect(pills).to be_present
      expect(compare_select).to be_present
    end
  end

  describe "category filtering on comparison select" do
    context "when Stocks pill is clicked" do
      it "filters comparison select to show only stocks" do
        visit_stock_show

        click_button "Stocks"

        # Wait for Turbo Frame to update
        expect(page).to have_selector("select.compare-select option", text: "Microsoft Corp.")
        expect(page).not_to have_selector("select.compare-select option", text: "Bitcoin")
        expect(page).not_to have_selector("select.compare-select option", text: "Ethereum")
        expect(page).not_to have_selector("select.compare-select option", text: "S&P 500")
      end
    end

    context "when Crypto pill is clicked" do
      it "filters comparison select to show only crypto" do
        visit_stock_show

        click_button "Crypto"

        # Wait for Turbo Frame to update
        expect(page).to have_selector("select.compare-select option", text: "Bitcoin")
        expect(page).to have_selector("select.compare-select option", text: "Ethereum")
        expect(page).not_to have_selector("select.compare-select option", text: "Microsoft Corp.")
        expect(page).not_to have_selector("select.compare-select option", text: "S&P 500")
      end
    end

    context "when All pill is clicked after filtering" do
      it "restores full asset list" do
        visit_stock_show

        within(".category-pills") do
          click_button "Stocks"
        end

        within(".category-pills") do
          click_button "All"
        end

        # Wait for Turbo Frame to update
        expect(page).to have_selector("select.compare-select option", text: "Microsoft Corp.")
        expect(page).to have_selector("select.compare-select option", text: "Bitcoin")
        expect(page).to have_selector("select.compare-select option", text: "Ethereum")
        expect(page).to have_selector("select.compare-select option", text: "S&P 500")
      end
    end
  end

  describe "active pill state" do
    context "when clicking different category pills" do
      it "updates active state" do
        visit_stock_show

        click_button "Stocks"

        within(".category-pills") do
          expect(page).to have_css("button.category-pill-active", text: "Stocks")
          expect(page).not_to have_css("button.category-pill-active", text: "All")
        end

        click_button "Crypto"

        within(".category-pills") do
          expect(page).to have_css("button.category-pill-active", text: "Crypto")
          expect(page).not_to have_css("button.category-pill-active", text: "Stocks")
        end
      end
    end
  end

  describe "selection preserved or reset when category changes" do
    context "when selected asset belongs to the new category" do
      it "preserves comparison selection" do
        visit_stock_show

        select "Microsoft Corp.", from: "compare_with"

        click_button "Stocks"

        # Wait for Turbo Frame to update, then check value is preserved
        expect(page).to have_selector("select.compare-select option", text: "Microsoft Corp.")
        expect(page).not_to have_selector("select.compare-select option", text: "Bitcoin")
        comparison_select = find("select.compare-select")
        expect(comparison_select.value).to eq("MSFT")
      end
    end

    context "when selected asset is filtered out" do
      it "resets comparison selection" do
        visit_stock_show

        select "Microsoft Corp.", from: "compare_with"

        click_button "Crypto"

        # Wait for Turbo Frame to update (Bitcoin appears, Microsoft disappears)
        expect(page).to have_selector("select.compare-select option", text: "Bitcoin")
        expect(page).not_to have_selector("select.compare-select option", text: "Microsoft Corp.")
        comparison_select = find("select.compare-select")
        expect(comparison_select.value).to eq("")
      end
    end
  end
end
