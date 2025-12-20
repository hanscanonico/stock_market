# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#quick_select_links" do
    let(:stock) { create(:stock) }

    before do
      # Set up routes helper context
      allow(helper).to receive(:stock_path) do |params|
        "/stocks/#{params[:id]}?#{params.except(:id).to_query}"
      end

      allow(helper).to receive(:investment_simulations_path) do |params|
        "/investment_simulations?#{params.to_query}"
      end
    end

    context "for stock path" do
      it "generates all quick select links" do
        result = helper.quick_select_links(
          path_helper: :stock_path,
          base_params: { id: stock.id }
        )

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

      it "includes start_date and end_date in period links" do
        result = helper.quick_select_links(
          path_helper: :stock_path,
          base_params: { id: stock.id }
        )

        expect(result).to include("start_date=")
        expect(result).to include("end_date=")
      end

      it "preserves base params in All link" do
        result = helper.quick_select_links(
          path_helper: :stock_path,
          base_params: { id: stock.id, compare_with: 123 }
        )

        # The "All" link should only have base params, no dates
        expect(result).to include("compare_with=123")
      end
    end

    context "for investment simulations path" do
      it "generates links with correct path" do
        result = helper.quick_select_links(
          path_helper: :investment_simulations_path,
          base_params: { stock_id: stock.id, amount: 100 }
        )

        expect(result).to include("investment_simulations")
        expect(result).to include("stock_id=#{stock.id}")
        expect(result).to include("amount=100")
      end
    end

    context "with empty base_params" do
      it "generates links without extra params" do
        result = helper.quick_select_links(
          path_helper: :investment_simulations_path,
          base_params: {}
        )

        expect(result).to include("1M")
        expect(result).to include("All")
      end
    end

    it "adds data-quick-select-target attribute to links" do
      result = helper.quick_select_links(
        path_helper: :investment_simulations_path,
        base_params: {}
      )

      expect(result).to include('data-quick-select-target="link"')
    end
  end

  describe "#date_input_field" do
    it "renders the date input partial" do
      form = double("form")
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

  describe "#quick_select_amounts" do
    it "returns the QUICK_SELECT_AMOUNTS constant" do
      expect(helper.quick_select_amounts).to eq(ApplicationHelper::QUICK_SELECT_AMOUNTS)
    end

    it "returns the correct preset amounts" do
      expect(helper.quick_select_amounts).to eq([100, 200, 500, 1000])
    end
  end

  describe "#amount_quick_select" do
    it "renders the amount quick select partial" do
      allow(helper).to receive(:render).and_return("<div>amount buttons</div>")

      helper.amount_quick_select(current_amount: 100)

      expect(helper).to have_received(:render).with(
        "shared/amount_quick_select",
        current_amount: 100
      )
    end

    it "renders with nil current_amount" do
      allow(helper).to receive(:render).and_return("<div>amount buttons</div>")

      helper.amount_quick_select(current_amount: nil)

      expect(helper).to have_received(:render).with(
        "shared/amount_quick_select",
        current_amount: nil
      )
    end
  end
end
