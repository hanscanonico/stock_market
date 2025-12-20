# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment Amount Quick Select", type: :feature do
  let(:stock) { create(:stock, name: "Test Stock", symbol: "TST") }

  before do
    create(:stock_value, stock: stock, date: 2.months.ago, close: 100.0)
    create(:stock_value, stock: stock, date: 1.month.ago, close: 110.0)
  end

  describe "amount quick select buttons rendering" do
    it "displays all four amount buttons" do
      visit investment_simulations_path

      expect(page).to have_button("$100")
      expect(page).to have_button("$200")
      expect(page).to have_button("$500")
      expect(page).to have_button("$1000")
    end

    it "renders buttons with correct data attributes" do
      visit investment_simulations_path

      amount_buttons = all(".amount-btn")
      expected_amounts = [100, 200, 500, 1000].map(&:to_s)
      expect(amount_buttons.length).to eq(expected_amounts.length)

      amounts = amount_buttons.pluck("data-amount")
      expect(amounts).to contain_exactly(*expected_amounts)
    end

    it "renders buttons with correct Stimulus controller attributes" do
      visit investment_simulations_path

      form_group = find(".form-group[data-controller='amount-select']")
      expect(form_group).to be_present

      amount_buttons = all(".amount-btn")
      amount_buttons.each do |button|
        expect(button["data-amount-select-target"]).to eq("button")
        expect(button["data-action"]).to include("click->amount-select#selectAmount")
      end
    end

    it "renders input field with correct Stimulus attributes" do
      visit investment_simulations_path

      amount_input = find_field("Investment Amount ($)")
      expect(amount_input["data-amount-select-target"]).to eq("input")
      expect(amount_input["data-action"]).to include("input->amount-select#handleInputChange")
    end

    it "shows no active button when amount field is empty" do
      visit investment_simulations_path

      amount_input = find_field("Investment Amount ($)")
      expect(amount_input.value).to be_blank

      expect(page).not_to have_css(".amount-btn.active")
    end

    it "shows active button when amount matches preset value" do
      visit investment_simulations_path(amount: 200)

      amount_input = find_field("Investment Amount ($)")
      expect(amount_input.value).to eq("200.0")

      active_button = find(".amount-btn.active")
      expect(active_button).to have_text("$200")
      expect(active_button["data-amount"]).to eq("200")
    end

    it "shows active button for $100 when amount is 100" do
      visit investment_simulations_path(amount: 100)

      active_button = find(".amount-btn.active")
      expect(active_button).to have_text("$100")
    end

    it "shows active button for $500 when amount is 500" do
      visit investment_simulations_path(amount: 500)

      active_button = find(".amount-btn.active")
      expect(active_button).to have_text("$500")
    end

    it "shows active button for $1000 when amount is 1000" do
      visit investment_simulations_path(amount: 1000)

      active_button = find(".amount-btn.active")
      expect(active_button).to have_text("$1000")
    end

    it "does not show active button for non-preset amounts" do
      visit investment_simulations_path(amount: 150)

      expect(page).not_to have_css(".amount-btn.active")
    end

    it "preserves selected amount when navigating back with preset value" do
      visit investment_simulations_path(amount: 200)

      amount_input = find_field("Investment Amount ($)")
      expect(amount_input.value).to eq("200.0")

      active_button = find(".amount-btn.active")
      expect(active_button).to have_text("$200")
    end
  end

  describe "form submission with preset amounts" do
    it "submits form successfully with $100 amount" do
      visit investment_simulations_path(amount: 100, stock_id: stock.id, start_date: 2.months.ago.to_date.to_s)

      expect(page).to have_content("Simulation Results")
    end

    it "submits form successfully with $500 amount" do
      visit investment_simulations_path(amount: 500, stock_id: stock.id, start_date: 2.months.ago.to_date.to_s)

      expect(page).to have_content("Simulation Results")
    end

    it "submits form successfully with $1000 amount" do
      visit investment_simulations_path(amount: 1000, stock_id: stock.id, start_date: 2.months.ago.to_date.to_s)

      expect(page).to have_content("Simulation Results")
    end
  end

  describe "button styling" do
    it "applies correct CSS classes to buttons" do
      visit investment_simulations_path

      amount_buttons = all(".amount-btn")
      expect(amount_buttons.length).to eq(4)

      amount_buttons.each do |button|
        expect(button[:class]).to include("amount-btn")
      end
    end

    it "applies active class to matching button" do
      visit investment_simulations_path(amount: 500)

      active_button = find(".amount-btn.active")
      expect(active_button[:class]).to include("active")
      expect(active_button).to have_text("$500")
    end

    it "renders amount quick select container" do
      visit investment_simulations_path

      container = find(".amount-quick-select")
      expect(container).to be_present
      expect(container.all(".amount-btn").length).to eq(4)
    end
  end
end
