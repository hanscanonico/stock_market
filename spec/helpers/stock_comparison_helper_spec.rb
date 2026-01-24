# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockComparisonHelper do
  describe "#comparison_value_class" do
    it "returns positive for positive values" do
      expect(helper.comparison_value_class(10.5)).to eq("positive")
    end

    it "returns negative for negative values" do
      expect(helper.comparison_value_class(-5.3)).to eq("negative")
    end

    it "returns positive for zero" do
      expect(helper.comparison_value_class(0)).to eq("positive")
    end
  end

  describe "#formatted_percent_change" do
    it "formats positive values with plus sign" do
      expect(helper.formatted_percent_change(10.5)).to eq("+10.50")
    end

    it "formats negative values with minus sign" do
      expect(helper.formatted_percent_change(-5.3)).to eq("-5.30")
    end

    it "formats zero with plus sign" do
      expect(helper.formatted_percent_change(0)).to eq("+0.00")
    end
  end

  describe "#formatted_price_difference" do
    it "formats positive price difference" do
      expect(helper.formatted_price_difference(25.50)).to eq("$+25.50")
    end

    it "formats negative price difference" do
      expect(helper.formatted_price_difference(-10.25)).to eq("$-10.25")
    end
  end

  describe "#comparison_winner_text" do
    let(:stock) { build(:stock, name: "Apple Inc.") }
    let(:comparison_stock) { build(:stock, name: "Microsoft Corp.") }

    it "returns winner text when main stock outperforms" do
      result = helper.comparison_winner_text(stock, comparison_stock, 5.5)
      expect(result).to eq("Apple Inc. outperformed Microsoft Corp. by 5.50%")
    end

    it "returns winner text when comparison stock outperforms" do
      result = helper.comparison_winner_text(stock, comparison_stock, -3.25)
      expect(result).to eq("Microsoft Corp. outperformed Apple Inc. by 3.25%")
    end

    it "returns nil when difference is negligible" do
      result = helper.comparison_winner_text(stock, comparison_stock, 0.005)
      expect(result).to be_nil
    end
  end

  describe "#show_comparison_winner?" do
    it "returns true when performance difference is significant" do
      stats = { difference: { performance: 0.5 } }
      expect(helper.show_comparison_winner?(stats)).to be true
    end

    it "returns false when performance difference is negligible" do
      stats = { difference: { performance: 0.001 } }
      expect(helper.show_comparison_winner?(stats)).to be false
    end

    it "returns false when stats is nil" do
      expect(helper.show_comparison_winner?(nil)).to be false
    end
  end
end
