# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceChange do
  describe "#change" do
    it "returns the absolute difference between the two prices" do
      expect(described_class.new(first_price: 100.0, last_price: 120.0).change).to eq(20.0)
    end

    it "is negative for a decline" do
      expect(described_class.new(first_price: 100.0, last_price: 90.0).change).to eq(-10.0)
    end
  end

  describe "#percent_change" do
    it "returns the change relative to the first price" do
      expect(described_class.new(first_price: 100.0, last_price: 120.0).percent_change).to eq(20.0)
    end

    context "with a zero first price" do
      it "returns 0 instead of infinity" do
        expect(described_class.new(first_price: 0.0, last_price: 100.0).percent_change).to eq(0)
      end
    end
  end

  describe ".series" do
    it "gives each value in percent of the first, with two decimals and the days without one" do
      expect(described_class.series([100_000.0, 108_372.4, nil, 96_042.0], from: 100_000)).to eq([0.0, 8.37, nil, -3.96])
    end

    it "has nothing to say about a line that starts at zero" do
      expect(described_class.series([0.0, 100.0], from: 0.0)).to eq([nil, nil])
    end
  end

  describe "#points" do
    it "is the change between two rates as they are written: 3.56% and 4.33%" do
      expect(described_class.new(first_price: BigDecimal("3.555"), last_price: BigDecimal("4.33")).points).to eq(0.77)
    end
  end
end
