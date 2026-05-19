# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::VortexCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(
          Assets::Value,
          high: row[:high].to_f, low: row[:low].to_f, close: row[:close].to_f
        )
      end
    end

    context "with fewer bars than period+1" do
      it "returns nil arrays" do
        values = build_values(Array.new(5) { { high: 110, low: 100, close: 105 } })
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:vi_plus]).to all(be_nil)
        expect(result[:vi_minus]).to all(be_nil)
      end
    end

    context "with enough data" do
      let(:bars) do
        Array.new(30) do |i|
          { high: 110.0 + (i % 5), low: 100.0 - (i % 3), close: 105.0 + (i % 4) }
        end
      end

      it "returns vi_plus and vi_minus of correct length" do
        values = build_values(bars)
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:vi_plus].length).to eq(30)
        expect(result[:vi_minus].length).to eq(30)
      end

      it "produces non-nil values near the end of the series" do
        values = build_values(bars)
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:vi_plus].last).to be_a(Float)
        expect(result[:vi_minus].last).to be_a(Float)
      end

      it "produces positive values for both VI+ and VI−" do
        values = build_values(bars)
        result = described_class.call(asset_values: values, period: 14)

        expect(result[:vi_plus].compact.last).to be_positive
        expect(result[:vi_minus].compact.last).to be_positive
      end
    end

    context "with warmup values" do
      it "returns only asset_values length" do
        warmup = build_values(Array.new(20) { { high: 110, low: 100, close: 105 } })
        values = build_values(Array.new(5) { { high: 112, low: 101, close: 106 } })

        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup)

        expect(result[:vi_plus].length).to eq(5)
        expect(result[:vi_minus].length).to eq(5)
      end
    end
  end
end
