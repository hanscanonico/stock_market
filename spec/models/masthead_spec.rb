# frozen_string_literal: true

require "rails_helper"

RSpec.describe Masthead do
  describe ".for" do
    it "formats the date as upper-case d-Mon-Y" do
      info = described_class.for(today: Date.new(2026, 5, 26))
      expect(info.date_label).to eq("26 MAY 2026")
    end

    it "writes the date in the reader's language", :aggregate_failures do
      I18n.with_locale(:fr) do
        expect(described_class.for(today: Date.new(2026, 12, 22)).date_label).to eq("22 DÉC. 2026")
        expect(described_class.for(today: Date.new(2027, 1, 1)).date_label).to eq("1ER JANV. 2027")
      end
    end

    it "passes the market label through" do
      info = described_class.for(today: Date.new(2026, 5, 26), market: "NASDAQ OPEN")
      expect(info.market_label).to eq("NASDAQ OPEN")
    end

    it "leaves market label nil by default" do
      expect(described_class.for(today: Date.new(2026, 5, 26)).market_label).to be_nil
    end
  end
end
