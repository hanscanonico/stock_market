# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetComparisonHelper do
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
    let(:comparison_asset) { build(:stock, name: "Microsoft Corp.") }

    context "when main stock outperforms" do
      it "returns winner text" do
        result = helper.comparison_winner_text(stock, comparison_asset, 5.5)
        expect(result).to eq("Apple Inc. outperformed Microsoft Corp. by 5.50 percentage points")
      end
    end

    context "when comparison stock outperforms" do
      it "returns winner text" do
        result = helper.comparison_winner_text(stock, comparison_asset, -3.25)
        expect(result).to eq("Microsoft Corp. outperformed Apple Inc. by 3.25 percentage points")
      end
    end

    context "when difference is negligible" do
      it "returns nil" do
        result = helper.comparison_winner_text(stock, comparison_asset, 0.005)
        expect(result).to be_nil
      end
    end
  end

  describe "#show_comparison_winner?" do
    context "when performance difference is significant" do
      it "returns true" do
        stats = { difference: { performance: 0.5 } }
        expect(helper.show_comparison_winner?(stats)).to be true
      end
    end

    context "when performance difference is negligible" do
      it "returns false" do
        stats = { difference: { performance: 0.001 } }
        expect(helper.show_comparison_winner?(stats)).to be false
      end
    end

    context "when stats is nil" do
      it "returns false" do
        expect(helper.show_comparison_winner?(nil)).to be false
      end
    end
  end
end
