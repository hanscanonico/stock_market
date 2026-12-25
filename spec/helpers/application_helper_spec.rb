# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper do
  describe "#format_asset_price" do
    it "shows two decimals from a dollar up" do
      expect(helper.format_asset_price(BigDecimal("3.81"), "USD")).to eq("$3.81")
    end

    it "shows four decimals under a dollar", :aggregate_failures do
      expect(helper.format_asset_price(BigDecimal("0.0001"), "USD")).to eq("$0.0001")
      expect(helper.format_asset_price(BigDecimal("0.321573"), "USD")).to eq("$0.3216")
      expect(helper.format_asset_price(0.05, "USD")).to eq("$0.0500")
    end

    it "shows four digits of a price that four decimals would cut short", :aggregate_failures do
      expect(helper.format_asset_price(BigDecimal("0.0502303"), "USD")).to eq("$0.05023")
      expect(helper.format_asset_price(0.003157325, "EUR")).to eq("€0.003157")
      expect(helper.format_asset_price(-0.00001234, "USD")).to eq("-$0.00001234")
    end

    it "leaves out the zeros past the fourth decimal, whatever sets the decimals", :aggregate_failures do
      expect(helper.format_asset_price(0.0034, "USD")).to eq("$0.0034")
      expect(helper.format_asset_price(0.0034, "USD", scale: 0.003157)).to eq("$0.0034")
      expect(helper.format_asset_price(BigDecimal("2.00015"), "USD", scale: BigDecimal("0.00015"))).to eq("$2.00015")
    end

    it "keeps a zero at two decimals" do
      expect(helper.format_asset_price(0, "USD")).to eq("$0.00")
    end

    it "writes it the French way in French, without letting a line break inside", :aggregate_failures do
      I18n.with_locale(:fr) do
        expect(helper.format_asset_price(22_214.8, "HKD")).to eq("22\u202F214,80\u00A0HK$")
        expect(helper.format_asset_price(-0.0502303, "USD")).to eq("-0,05023\u00A0$")
      end
    end

    it "shows a dash for no price" do
      expect(helper.format_asset_price(nil, "USD")).to eq("—")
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
end
