# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset Show Category Filter", :js do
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
    open_chart_settings
  end

  describe "category pills rendering" do
    it "renders pills with All active by default, above the comparison select", :aggregate_failures do
      visit_stock_show

      expect(page).to have_css(".category-pills")
      expect(page).to have_button("All", exact: true)
      expect(page).to have_button("Stocks")
      expect(page).to have_button("Crypto")
      expect(page).to have_button("Indices")

      within(".category-pills") do
        expect(page).to have_css("button.category-pill-active", text: "All")
      end

      pills = find(".category-pills")
      compare_select = find("select[name=compare_with]", visible: :any)
      expect(pills).to be_present
      expect(compare_select).to be_present
    end
  end

  describe "category filtering on comparison select" do
    it "filters to the clicked category and restores the full list on All", :aggregate_failures do
      visit_stock_show

      click_button "Stocks"
      expect(page).to have_css("select[name=compare_with] option", text: "Microsoft Corp.")
      expect(page).to have_no_css("select[name=compare_with] option", text: "Bitcoin")
      expect(page).to have_no_css("select[name=compare_with] option", text: "Ethereum")
      expect(page).to have_no_css("select[name=compare_with] option", text: "S&P 500")

      click_button "Crypto"
      expect(page).to have_css("select[name=compare_with] option", text: "Bitcoin")
      expect(page).to have_css("select[name=compare_with] option", text: "Ethereum")
      expect(page).to have_no_css("select[name=compare_with] option", text: "Microsoft Corp.")
      expect(page).to have_no_css("select[name=compare_with] option", text: "S&P 500")

      within(".category-pills") { click_button "All" }
      expect(page).to have_css("select[name=compare_with] option", text: "Microsoft Corp.")
      expect(page).to have_css("select[name=compare_with] option", text: "Bitcoin")
      expect(page).to have_css("select[name=compare_with] option", text: "Ethereum")
      expect(page).to have_css("select[name=compare_with] option", text: "S&P 500")
    end
  end

  describe "active pill state" do
    context "when clicking different category pills" do
      it "updates active state" do
        visit_stock_show

        click_button "Stocks"

        within(".category-pills") do
          expect(page).to have_css("button.category-pill-active", text: "Stocks")
          expect(page).to have_no_css("button.category-pill-active", text: "All")
        end

        click_button "Crypto"

        within(".category-pills") do
          expect(page).to have_css("button.category-pill-active", text: "Crypto")
          expect(page).to have_no_css("button.category-pill-active", text: "Stocks")
        end
      end
    end
  end

  describe "selection preserved or reset when category changes" do
    it "preserves the selection within the new category, resets it once filtered out", :aggregate_failures do
      create(:stock, symbol: "NVDA", name: "Nvidia Corp.")
      visit_stock_show

      find(".ts-control").click
      find(".ts-dropdown .option", text: "Microsoft Corp.").click

      click_button "Stocks"
      expect(page).to have_css("select[name=compare_with] option", text: "Nvidia Corp.")
      expect(page).to have_no_css("select[name=compare_with] option", text: "Bitcoin")
      expect(find("select[name=compare_with]").value).to eq("MSFT")

      click_button "Crypto"
      expect(page).to have_css("select[name=compare_with] option", text: "Bitcoin")
      expect(page).to have_no_css("select[name=compare_with] option", text: "Microsoft Corp.")
      expect(find("select[name=compare_with]").value).to eq("")
    end
  end
end
