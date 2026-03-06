# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment Amount Quick Select", type: :feature do
  let(:stock) { create(:stock, name: "Test Stock", symbol: "TST") }

  before do
    create(:stock_value, asset: stock, date: 2.months.ago, close: 100.0)
    create(:stock_value, asset: stock, date: 1.month.ago, close: 110.0)
  end

  describe "amount quick select rendering" do
    it "displays all preset amount options plus custom" do
      visit investment_simulations_path

      expect(page).to have_content("$100")
      expect(page).to have_content("$200")
      expect(page).to have_content("$500")
      expect(page).to have_content("$1000")
      expect(page).to have_content("Custom:")
    end

    it "renders radio buttons for preset amounts" do
      visit investment_simulations_path

      amount_labels = all(".amount-btn")
      # 4 presets + 1 custom
      expect(amount_labels.length).to eq(5)
    end

    it "renders radio buttons with correct values" do
      visit investment_simulations_path

      expect(page).to have_field("amount", with: "100", type: "radio")
      expect(page).to have_field("amount", with: "200", type: "radio")
      expect(page).to have_field("amount", with: "500", type: "radio")
      expect(page).to have_field("amount", with: "1000", type: "radio")
      expect(page).to have_field("amount", with: "custom", type: "radio")
    end

    context "when no amount is provided" do
      it "shows no checked radio" do
        visit investment_simulations_path

        all_radios = all("input[type='radio'][name='amount']")
        all_radios.each do |radio|
          expect(radio).not_to be_checked
        end
      end
    end

    context "when amount matches preset value" do
      it "shows checked radio" do
        visit investment_simulations_path(amount: 200)

        radio = find("input[type='radio'][name='amount'][value='200']")
        expect(radio).to be_checked
      end
    end

    context "when amount does not match any preset" do
      it "shows checked custom radio" do
        visit investment_simulations_path(amount: 150)

        custom_radio = find("input[type='radio'][name='amount'][value='custom']")
        expect(custom_radio).to be_checked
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
        amount: "custom",
        custom_amount: 250,
        asset_symbol: stock.symbol,
        start_date: 2.months.ago.to_date.to_s
      )

      expect(page).to have_content("Simulation Results")
    end
  end

  describe "container styling" do
    it "renders amount quick select container" do
      visit investment_simulations_path

      container = find(".amount-quick-select")
      expect(container).to be_present
    end

    it "renders all amount options with correct class" do
      visit investment_simulations_path

      amount_labels = all(".amount-btn")
      expect(amount_labels.length).to eq(5)

      amount_labels.each do |label|
        expect(label[:class]).to include("amount-btn")
      end
    end
  end
end
