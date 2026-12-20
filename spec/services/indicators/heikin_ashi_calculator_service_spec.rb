# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::HeikinAshiCalculatorService do
  describe ".call" do
    def rows(result)
      result.values.transpose.map { |row| result.keys.zip(row).to_h }
    end

    def build_values(bars)
      bars.map do |b|
        instance_double(Assets::Value,
                        open: b[:o].to_f,
                        high: b[:h].to_f,
                        low: b[:l].to_f,
                        close: b[:c].to_f)
      end
    end

    context "with empty data" do
      it "returns an empty result" do
        result = described_class.call(asset_values: [])

        expect(result.values).to all(be_empty)
      end
    end

    context "basic correctness" do
      let(:bars) do
        [
          { o: 100, h: 110, l: 90, c: 105 },
          { o: 105, h: 115, l: 95, c: 110 },
          { o: 110, h: 120, l: 100, c: 108 }
        ]
      end
      let(:values) { build_values(bars) }

      it "returns the same length as asset_values" do
        result = described_class.call(asset_values: values)

        expect(result.values.map(&:length)).to all(eq(3))
      end

      it "names the ha_open, ha_high, ha_low and ha_close outputs" do
        result = described_class.call(asset_values: values)

        expect(result.keys).to contain_exactly(:ha_open, :ha_high, :ha_low, :ha_close)
      end

      it "computes ha_close as the average of OHLC" do
        result = described_class.call(asset_values: values)

        expected = (100 + 110 + 90 + 105) / 4.0
        expect(result[:ha_close].first).to be_within(0.001).of(expected)
      end

      it "uses (open + close) / 2 for the first bar ha_open" do
        result = described_class.call(asset_values: values)

        expected = (100 + 105) / 2.0
        expect(result[:ha_open].first).to be_within(0.001).of(expected)
      end

      it "ensures ha_high >= ha_open and ha_close" do
        result = described_class.call(asset_values: values)

        rows(result).each do |bar|
          expect(bar[:ha_high]).to be >= bar[:ha_open]
          expect(bar[:ha_high]).to be >= bar[:ha_close]
        end
      end

      it "ensures ha_low <= ha_open and ha_close" do
        result = described_class.call(asset_values: values)

        rows(result).each do |bar|
          expect(bar[:ha_low]).to be <= bar[:ha_open]
          expect(bar[:ha_low]).to be <= bar[:ha_close]
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values([{ o: 100, h: 110, l: 90, c: 105 }])
        values = build_values([{ o: 105, h: 115, l: 95, c: 110 }])
        result = described_class.call(asset_values: values, warmup_values: warmup)

        expect(result.values.map(&:length)).to all(eq(1))
      end
    end
  end
end
