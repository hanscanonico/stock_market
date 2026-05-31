# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::SeriesResolverService do
  let(:make_val) { ->(c) { double("AssetValue", close: c, high: c + 1, low: c - 1) } }

  describe "price kind" do
    it "returns the close values" do
      values = [make_val.call(100.0), make_val.call(110.0), make_val.call(120.0)]
      result = described_class.call(asset_values: values, kind: "price", output: "value")
      expect(result).to eq([100.0, 110.0, 120.0])
    end
  end

  describe "single-output array calculator (RSI)" do
    it "returns a numeric array" do
      values = (1..30).map { |i| make_val.call(i * 5.0) }
      result = described_class.call(asset_values: values, kind: "rsi", period: 14, output: "value")
      expect(result).to be_a(Array)
      expect(result.size).to eq(30)
    end
  end

  describe "multi-output hash calculator (MACD)" do
    it "extracts the specified output key" do
      values = (1..60).map { |i| make_val.call(50.0 + (i * 0.5)) }
      result = described_class.call(asset_values: values, kind: "macd", output: "macd")
      expect(result).to be_a(Array)
      expect(result.size).to eq(60)
    end
  end

  describe "array-of-hashes calculator (Bollinger Bands)" do
    it "extracts the specified hash key from each element" do
      values = (1..30).map { |i| make_val.call(100.0 + i) }
      result = described_class.call(asset_values: values, kind: "bollinger_bands", period: 20, output: "middle")
      expect(result).to be_a(Array)
      expect(result.size).to eq(30)
      non_nil = result.compact
      expect(non_nil).to all(be_a(Numeric))
    end
  end

  describe "unknown or non-alertable indicator" do
    it "raises ArgumentError" do
      expect do
        described_class.call(asset_values: [], kind: "adx", output: "value")
      end.to raise_error(ArgumentError, /non-alertable/)
    end
  end
end
