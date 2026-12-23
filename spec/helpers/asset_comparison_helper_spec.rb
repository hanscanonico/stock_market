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

  describe "#comparison_card_change" do
    it "signs a change and colours it by its sign, zero counting as a rise", :aggregate_failures do
      expect(helper.comparison_card_change(10.5)).to eq('<span class="positive">+10.50%</span>')
      expect(helper.comparison_card_change(-5.3)).to eq('<span class="negative">-5.30%</span>')
      expect(helper.comparison_card_change(0)).to eq('<span class="positive">+0.00%</span>')
    end

    it "treats a fall too small to show as zero", :aggregate_failures do
      expect(helper.comparison_card_change(BigDecimal("-0.004"))).to eq('<span class="positive">+0.00%</span>')
      expect(helper.comparison_card_change(BigDecimal("-0.006"))).to eq('<span class="negative">-0.01%</span>')
    end

    it "rounds a half away from zero", :aggregate_failures do
      expect(helper.comparison_card_change(BigDecimal("1.005"))).to include("+1.01%")
      expect(helper.comparison_card_change(BigDecimal("-1.005"))).to include("-1.01%")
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
  end

  describe "#show_comparison_winner?" do
    context "when performance difference is significant" do
      it "returns true" do
        stats = { difference: 0.5 }
        expect(helper.show_comparison_winner?(stats)).to be true
      end
    end

    context "when performance difference is negligible" do
      it "returns false" do
        stats = { difference: 0.001 }
        expect(helper.show_comparison_winner?(stats)).to be false
      end
    end
  end
end
