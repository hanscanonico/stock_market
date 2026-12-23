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
    include ActiveSupport::Testing::TimeHelpers

    def buttons_on(date)
      travel_to date.in_time_zone.noon
      Nokogiri::HTML.fragment(helper.quick_select_buttons).css("button")
    end

    # Between them, the two days tell a calendar period from a count of days, but for 20Y: always 7,305 until 2100.
    it "starts each button on the first day of its period" do
      starts = [Date.new(2026, 3, 31), Date.new(2028, 10, 15)].map do |date|
        buttons_on(date).to_h { |button| [button.text, button["data-start-date"]] }
      end

      expect(starts).to eq(
        [
          { "1M" => "2026-02-28", "3M" => "2025-12-31", "6M" => "2025-09-30", "1Y" => "2025-03-31",
            "2Y" => "2024-03-31", "5Y" => "2021-03-31", "10Y" => "2016-03-31", "20Y" => "2006-03-31",
            "30Y" => "1996-03-31", "YTD" => "2026-01-01", "All" => "" },
          { "1M" => "2028-09-15", "3M" => "2028-07-15", "6M" => "2028-04-15", "1Y" => "2027-10-15",
            "2Y" => "2026-10-15", "5Y" => "2023-10-15", "10Y" => "2018-10-15", "20Y" => "2008-10-15",
            "30Y" => "1998-10-15", "YTD" => "2028-01-01", "All" => "" }
        ]
      )
    end

    it "ends every button today, but All" do
      ends = buttons_on(Date.new(2026, 3, 31)).pluck("data-end-date")

      expect(ends).to eq((["2026-03-31"] * 10) + [""])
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
