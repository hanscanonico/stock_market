# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment Amount Quick Select", type: :feature, js: true do
  let(:stock) { create(:stock, name: "Test Stock", symbol: "TST") }

  before do
    create(:stock_value, asset: stock, date: 2.months.ago, close: 100.0)
    create(:stock_value, asset: stock, date: 1.month.ago, close: 110.0)
  end

  describe "amount quick select rendering" do
    it "renders presets, custom input, and container with no amount active by default", :aggregate_failures do
      visit investment_simulations_path

      expect(page).to have_content("$100")
      expect(page).to have_content("$200")
      expect(page).to have_content("$500")
      expect(page).to have_content("$1000")
      expect(page).to have_content("Custom:")

      expect(page).to have_css("button.amount-btn", count: 4)
      expect(page).to have_field("amount", type: "number")

      container = find(".amount-quick-select")
      expect(container).to be_present

      all("button.amount-btn").each do |btn|
        expect(btn[:class]).not_to include("active")
      end
    end

    context "when amount matches preset value" do
      it "shows active class on matching preset button" do
        visit investment_simulations_path(amount: 200)

        expect(page).to have_css("button.amount-btn.active", count: 1)
        active_button = find("button.amount-btn.active")
        expect(active_button).to have_content("$200")
      end
    end

    context "when amount does not match any preset" do
      it "shows no active preset button and fills the number input" do
        visit investment_simulations_path(amount: 150)

        all("button.amount-btn").each do |btn|
          expect(btn[:class]).not_to include("active")
        end
        expect(find("input[name='amount'][type='number']").value).to eq("150.0")
      end
    end
  end

  describe "form submission with preset amounts" do
    it "submits form successfully with $100 amount" do
      visit investment_simulations_path(amount: 100, asset_symbol: stock.symbol, start_date: 2.months.ago.to_date.to_s)

      expect(page).to have_content("Simulation Results")
    end

    it "submits form successfully with $500 amount" do
      visit investment_simulations_path(amount: 500, asset_symbol: stock.symbol, start_date: 2.months.ago.to_date.to_s)

      expect(page).to have_content("Simulation Results")
    end

    it "submits form successfully with $1000 amount" do
      visit investment_simulations_path(amount: 1000, asset_symbol: stock.symbol, start_date: 2.months.ago.to_date.to_s)

      expect(page).to have_content("Simulation Results")
    end
  end

  describe "form submission with custom amount" do
    it "submits form successfully with custom amount" do
      visit investment_simulations_path(
        amount: 250,
        asset_symbol: stock.symbol,
        start_date: 2.months.ago.to_date.to_s
      )

      expect(page).to have_content("Simulation Results")
    end
  end
end
