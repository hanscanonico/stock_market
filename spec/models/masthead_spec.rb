# frozen_string_literal: true

require "rails_helper"

RSpec.describe Masthead do
  describe ".for" do
    it "builds volume from year minus founding year" do
      info = described_class.for(today: Date.new(2026, 5, 26))
      expect(info.volume_roman).to eq("III") # 2026 - 2023
    end

    it "sets issue number to day-of-year" do
      info = described_class.for(today: Date.new(2026, 5, 26))
      expect(info.issue_number).to eq(146)
    end

    it "formats the date as upper-case d-Mon-Y" do
      info = described_class.for(today: Date.new(2026, 5, 26))
      expect(info.date_label).to eq("26 MAY 2026")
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
