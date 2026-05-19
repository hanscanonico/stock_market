# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::KlingerCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(
          Assets::Value,
          high: row[:high].to_f, low: row[:low].to_f,
          close: row[:close].to_f, volume: row[:volume].to_f
        )
      end
    end

    context "with fewer bars than EMA_SLOW" do
      it "returns nil arrays" do
        values = build_values(Array.new(30) { { high: 110, low: 100, close: 105, volume: 1_000_000 } })
        result = described_class.call(asset_values: values)

        expect(result[:ko]).to all(be_nil)
        expect(result[:signal]).to all(be_nil)
      end
    end

    context "with enough data" do
      let(:bars) do
        Array.new(80) do |i|
          { high: 110.0 + (i % 7), low: 100.0 - (i % 3), close: 105.0 + (i % 5), volume: 1_000_000 }
        end
      end

      it "returns ko and signal arrays of correct length" do
        values = build_values(bars)
        result = described_class.call(asset_values: values)

        expect(result[:ko].length).to eq(80)
        expect(result[:signal].length).to eq(80)
      end

      it "produces non-nil KO values near the end of the series" do
        values = build_values(bars)
        result = described_class.call(asset_values: values)

        expect(result[:ko].compact).not_to be_empty
        expect(result[:ko].last).to be_a(Float)
      end

      it "produces non-nil signal values after sufficient bars" do
        values = build_values(bars)
        result = described_class.call(asset_values: values)

        expect(result[:signal].compact).not_to be_empty
      end
    end

    context "with warmup values" do
      it "returns only asset_values length" do
        warmup = build_values(Array.new(60) { { high: 110, low: 100, close: 105, volume: 1_000_000 } })
        values = build_values(Array.new(5) { { high: 112, low: 101, close: 106, volume: 1_200_000 } })

        result = described_class.call(asset_values: values, warmup_values: warmup)

        expect(result[:ko].length).to eq(5)
        expect(result[:signal].length).to eq(5)
      end
    end
  end
end
