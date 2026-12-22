# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::BollingerBandsCalculatorService do
  describe ".call" do
    def rows(result)
      result.values.transpose.map { |row| result.keys.zip(row).to_h }
    end

    def build_values(closes)
      closes.map.with_index do |close, i|
        instance_double(Assets::Value, close: close, date: i.days.ago.to_date)
      end
    end

    context "during warmup period" do
      it "returns nil for the first period - 1 entries" do
        values = build_values([10, 20, 30, 40])
        result = described_class.call(asset_values: values, period: 3)

        expect(result[:middle][0]).to be_nil
        expect(result[:middle][1]).to be_nil
      end
    end

    context "middle band equals SMA" do
      it "computes middle band as the rolling average" do
        values = build_values([10, 20, 30, 40])
        result = described_class.call(asset_values: values, period: 3)

        expect(result[:middle][2]).to be_within(0.001).of(20.0)
        expect(result[:middle][3]).to be_within(0.001).of(30.0)
      end
    end

    context "upper and lower bands" do
      it "places upper band above and lower band below the middle" do
        values = build_values([10, 20, 30, 40, 50])
        result = described_class.call(asset_values: values, period: 3)

        rows(result).reject { |band| band[:upper].nil? }.each do |band|
          expect(band[:upper]).to be > band[:middle]
          expect(band[:lower]).to be < band[:middle]
        end
      end

      it "offsets upper and lower by 2 standard deviations" do
        values = build_values([10, 20, 30])
        result = described_class.call(asset_values: values, period: 3)
        band = rows(result)[2]

        mean = 20.0
        variance = (((10 - mean)**2) + ((20 - mean)**2) + ((30 - mean)**2)) / 3.0
        stddev = Math.sqrt(variance)

        expect(band[:upper]).to be_within(0.001).of(mean + (2 * stddev))
        expect(band[:lower]).to be_within(0.001).of(mean - (2 * stddev))
      end
    end

    context "with constant prices" do
      it "produces zero-width bands (stddev = 0)" do
        values = build_values([100, 100, 100])
        result = described_class.call(asset_values: values, period: 3)
        band = rows(result)[2]

        expect(band[:upper]).to be_within(0.001).of(100.0)
        expect(band[:middle]).to be_within(0.001).of(100.0)
        expect(band[:lower]).to be_within(0.001).of(100.0)
      end
    end

    context "with decimal close prices" do
      # Means of 2 and 4, standard deviations of 1 and 3.
      it "follows the closes that enter and leave the period" do
        closes = [1, 1, 3, 3, 9].map(&:to_d)
        result = described_class.call(asset_values: build_values(closes), period: 4)

        expect(result).to eq(middle: [nil, nil, nil, 2, 4], upper: [nil, nil, nil, 4, 10], lower: [nil, nil, nil, 0, -2])
      end

      it "starts once the history is as long as the period" do
        middles = [2, 3].map do |size|
          described_class.call(asset_values: build_values([10.to_d] * size), period: 3)[:middle]
        end

        expect(middles).to eq([[nil, nil], [nil, nil, 10]])
      end

      it "puts the bands on a price that no longer moves" do
        closes = ["1234.5678", "0.1", "0.1", "0.1"].map(&:to_d)
        result = described_class.call(asset_values: build_values(closes), period: 3)

        expect(result.values.map(&:last)).to all(eq("0.1".to_d))
      end
    end

    context "with the floats of an Arena replay" do
      it "measures small moves on a large price" do
        result = described_class.call(asset_values: build_values([1e9, 1e9 + 1, 1e9 + 2, 1e9 + 1]), period: 4)

        expect(result[:upper].last - result[:middle].last).to be_within(1e-3).of(2 * Math.sqrt(0.5))
      end

      it "keeps a large price that has left the period out of the bands" do
        closes = [1e9, 0.1, 0.1, 0.1]
        result = described_class.call(asset_values: build_values(closes), period: 3)

        expect(result.values.map(&:last)).to all(be_within(1e-12).of(0.1))
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values([10, 20, 30, 40, 50])
        values = build_values([60, 70, 80])
        result = described_class.call(asset_values: values, period: 3, warmup_values: warmup)

        expect(result.values.map(&:length)).to all(eq(values.length))
      end

      it "produces non-nil first value given sufficient warmup" do
        warmup = build_values([10, 20, 30])
        values = build_values([40, 50])
        result = described_class.call(asset_values: values, period: 3, warmup_values: warmup)

        expect(result[:middle].first).not_to be_nil
      end

      it "falls back to nil for insufficient warmup" do
        warmup = build_values([10])
        values = build_values([20, 30])
        result = described_class.call(asset_values: values, period: 3, warmup_values: warmup)

        expect(result[:middle].first).to be_nil
        expect(result[:middle].last).not_to be_nil
      end
    end

    context "with empty input" do
      it "returns empty series" do
        result = described_class.call(asset_values: [], period: 20)

        expect(result.values).to all(eq([]))
      end
    end
  end
end
