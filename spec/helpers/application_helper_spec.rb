# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper do
  describe "#format_asset_price" do
    it "shows two decimals from a dollar up" do
      expect(helper.format_asset_price(BigDecimal("3.81"), "USD")).to eq("$3.81")
    end

    it "shows a penny stock's stored four decimals" do
      expect(helper.format_asset_price(BigDecimal("0.0001"), "USD")).to eq("$0.0001")
    end

    it "keeps a zero at two decimals" do
      expect(helper.format_asset_price(0, "USD")).to eq("$0.00")
    end

    it "shows a dash for no price" do
      expect(helper.format_asset_price(nil, "USD")).to eq("—")
    end
  end

  describe "#quick_select_buttons" do
    it "generates all quick select buttons" do
      result = helper.quick_select_buttons

      expect(result).to include("1M")
      expect(result).to include("3M")
      expect(result).to include("6M")
      expect(result).to include("1Y")
      expect(result).to include("2Y")
      expect(result).to include("5Y")
      expect(result).to include("10Y")
      expect(result).to include("20Y")
      expect(result).to include("30Y")
      expect(result).to include("YTD")
      expect(result).to include("All")
    end

    it "includes start_date and end_date data attributes" do
      result = helper.quick_select_buttons

      expect(result).to include("data-start-date=")
      expect(result).to include("data-end-date=")
    end

    it "generates buttons with type button" do
      result = helper.quick_select_buttons

      expect(result).to include('type="button"')
    end

    it "includes Stimulus action data attribute" do
      result = helper.quick_select_buttons

      expect(result).to include("data-action")
    end

    it "adds quick-btn class to buttons" do
      result = helper.quick_select_buttons

      expect(result).to include('class="quick-btn"')
    end

    it "includes All button with empty date attributes" do
      result = helper.quick_select_buttons

      expect(result).to include(">All</button>")
    end
  end

  describe "#date_input_field" do
    it "renders the date input partial" do
      form = instance_double(ActionView::Helpers::FormBuilder)
      allow(helper).to receive(:render).and_return("<input type='date'>")

      helper.date_input_field(
        form: form,
        field_name: :start_date,
        label_text: "Start Date:",
        value: Date.current
      )

      expect(helper).to have_received(:render).with(
        "shared/date_input",
        form: form,
        field_name: :start_date,
        label_text: "Start Date:",
        field_value: Date.current
      )
    end
  end

  describe "QUICK_SELECT_OPTIONS" do
    it "contains all expected periods" do
      labels = ApplicationHelper::QUICK_SELECT_OPTIONS.pluck(:label)

      expect(labels).to eq(%w[1M 3M 6M 1Y 2Y 5Y 10Y 20Y 30Y])
    end

    it "has correct period durations" do
      options = ApplicationHelper::QUICK_SELECT_OPTIONS

      expect(options.find { |o| o[:label] == "1M" }[:period]).to eq(1.month)
      expect(options.find { |o| o[:label] == "1Y" }[:period]).to eq(1.year)
      expect(options.find { |o| o[:label] == "10Y" }[:period]).to eq(10.years)
    end
  end

  describe "#amount_quick_select" do
    it "renders the amount quick select partial" do
      allow(helper).to receive(:render).and_return("<div>amount buttons</div>")

      helper.amount_quick_select(current_amount: 100)

      expect(helper).to have_received(:render).with(
        "shared/amount_quick_select",
        current_amount: 100,
        quick_select_amounts: ApplicationHelper::QUICK_SELECT_AMOUNTS,
        currency: "USD"
      )
    end

    it "renders with nil current_amount" do
      allow(helper).to receive(:render).and_return("<div>amount buttons</div>")

      helper.amount_quick_select(current_amount: nil)

      expect(helper).to have_received(:render).with(
        "shared/amount_quick_select",
        current_amount: nil,
        quick_select_amounts: ApplicationHelper::QUICK_SELECT_AMOUNTS,
        currency: "USD"
      )
    end
  end
end
