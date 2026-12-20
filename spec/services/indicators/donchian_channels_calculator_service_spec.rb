# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::DonchianChannelsCalculatorService do
  describe ".call" do
    def rows(result)
      result.values.transpose.map { |row| result.keys.zip(row).to_h }
    end

    def build_values(highs, lows)
      highs.each_with_index.map do |high, i|
        instance_double(Assets::Value, high: high.to_f, low: lows[i].to_f)
      end
    end

    context "with insufficient data" do
      context "fewer bars than period" do
        it "returns all nils" do
          values = build_values([10, 11], [8, 9])
          result = described_class.call(asset_values: values, period: 5)

          expect(result.values.flatten).to all(be_nil)
        end
      end
    end

    context "basic correctness" do
      let(:highs) { [100, 105, 102, 110, 108, 106, 112, 109, 107, 115] }
      let(:lows)  { [95,  99,  97,  103, 101, 99,  105, 102, 100, 108] }

      it "returns the same length as asset_values" do
        values = build_values(highs, lows)
        result = described_class.call(asset_values: values, period: 5)

        expect(result.values.map(&:length)).to all(eq(highs.length))
      end

      it "upper >= middle >= lower for all non-nil values" do
        values = build_values(highs, lows)
        result = described_class.call(asset_values: values, period: 5)

        rows(result).reject { |band| band[:upper].nil? }.each do |band|
          expect(band[:upper]).to be >= band[:middle]
          expect(band[:middle]).to be >= band[:lower]
        end
      end

      it "middle equals (upper + lower) / 2" do
        values = build_values(highs, lows)
        result = described_class.call(asset_values: values, period: 5)

        rows(result).reject { |band| band[:upper].nil? }.each do |band|
          expect(band[:middle]).to be_within(0.001).of((band[:upper] + band[:lower]) / 2.0)
        end
      end
    end

    context "known-vector test" do
      it "returns the exact highest high and lowest low over the period" do
        highs  = [100.0, 110.0, 105.0]
        lows   = [90.0,  85.0,  95.0]
        values = build_values(highs, lows)
        result = described_class.call(asset_values: values, period: 3)

        last = rows(result).last
        expect(last[:upper]).to be_within(0.001).of(110.0)
        expect(last[:lower]).to be_within(0.001).of(85.0)
        expect(last[:middle]).to be_within(0.001).of(97.5)
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(20, 100.0), Array.new(20, 90.0))
        values = build_values([105.0, 106.0], [95.0, 96.0])
        result = described_class.call(asset_values: values, period: 20, warmup_values: warmup)

        expect(result.values.map(&:length)).to all(eq(2))
      end
    end
  end
end
