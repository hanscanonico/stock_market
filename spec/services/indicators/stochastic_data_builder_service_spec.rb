# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::StochasticDataBuilderService do
  let(:stock) { build_stubbed(:stock) }
  let(:asset_values) do
    (1..30).map do |i|
      build_stubbed(:stock_value, asset: stock, date: (31 - i).days.ago,
                                  close: 100.0 + ((i % 5) * 2), high: 110.0 + ((i % 5) * 2),
                                  low: 90.0 + ((i % 5) * 2))
    end
  end

  describe ".call" do
    context "with a single period" do
      subject(:result) { described_class.call(asset_values: asset_values, periods: [14]) }

      it "returns two datasets (%K and %D)" do
        expect(result.length).to eq(2)
      end

      it "labels the first dataset with %K" do
        expect(result.first[:label]).to include("%K")
      end

      it "labels the second dataset with %D" do
        expect(result.last[:label]).to include("%D")
      end

      it "sets pointRadius to 0 on both datasets" do
        result.each { |ds| expect(ds[:pointRadius]).to eq(0) }
      end

      it "sets pane to stochastic on both datasets" do
        result.each { |ds| expect(ds[:pane]).to eq("stochastic") }
      end

      it "uses a solid line for %K (borderDash empty)" do
        expect(result.first[:borderDash]).to eq([])
      end

      it "uses a dashed line for %D" do
        expect(result.last[:borderDash]).to eq([4, 4])
      end

      it "returns data arrays matching input length" do
        result.each { |ds| expect(ds[:data].length).to eq(asset_values.length) }
      end

      it "uses the correct color for period 14" do
        expect(result.first[:borderColor]).to eq(Indicators::StochasticDataBuilderService::STOCHASTIC_COLORS[14])
        expect(result.last[:borderColor]).to eq(Indicators::StochasticDataBuilderService::STOCHASTIC_COLORS[14])
      end
    end

    context "with multiple periods" do
      subject(:result) { described_class.call(asset_values: asset_values, periods: [5, 9, 14, 21]) }

      it "returns two datasets per period" do
        expect(result.length).to eq(8)
      end

      it "assigns distinct labels across all datasets" do
        labels = result.pluck(:label)
        expect(labels.uniq.length).to eq(8)
      end
    end

    context "with empty periods" do
      it "returns an empty array" do
        result = described_class.call(asset_values: asset_values, periods: [])

        expect(result).to eq([])
      end
    end

    context "with warmup_values" do
      let(:warmup_values) do
        (1..17).map do |i|
          build_stubbed(:stock_value, asset: stock, date: (48 - i).days.ago,
                                      close: 95.0 + i, high: 97.0 + i, low: 93.0 + i)
        end
      end

      it "data arrays still match asset_values length" do
        result = described_class.call(asset_values: asset_values, periods: [14], warmup_values: warmup_values)

        result.each { |ds| expect(ds[:data].length).to eq(asset_values.length) }
      end
    end
  end
end
