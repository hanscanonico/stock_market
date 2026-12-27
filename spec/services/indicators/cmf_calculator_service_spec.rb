# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::CmfCalculatorService do
  describe ".call" do
    def build_values(data)
      data.map do |row|
        instance_double(Assets::Value,
                        high: row[:high].to_f,
                        low: row[:low].to_f,
                        close: row[:close].to_f,
                        volume: row[:volume].to_f)
      end
    end

    def uniform_bar(price, volume = 1000)
      { high: price + 1, low: price - 1, close: price, volume: volume }
    end

    context "with insufficient data" do
      it "returns all nils for fewer bars than period" do
        values = build_values(Array.new(5) { uniform_bar(100) })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result).to all(be_nil)
      end
    end

    context "basic correctness" do
      it "returns values in the -1..1 range" do
        closes = (1..25).map { |i| 100.0 + (i % 5) }
        values = build_values(closes.map { |c| uniform_bar(c) })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.compact).to be_present.and all(be_between(-1.0, 1.0))
      end

      it "returns nil before period bars are available" do
        values = build_values(Array.new(25) { uniform_bar(100) })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.first(19)).to all(be_nil)
      end

      it "returns the same length as asset_values" do
        values = build_values(Array.new(25) { uniform_bar(100) })
        result = described_class.call(asset_values: values, period: 20).fetch(:value)

        expect(result.length).to eq(25)
      end
    end

    context "with bars that can be followed on paper" do
      # Money flow multipliers of 0.5, -1 and 1, then a day without a range: 0.
      let(:values) do
        build_values([{ high: 104, low: 100, close: 103, volume: 100 }, { high: 104, low: 100, close: 100, volume: 300 },
                      { high: 104, low: 100, close: 104, volume: 200 }, { high: 104, low: 104, close: 104, volume: 400 }])
      end

      it "divides the money flow of the last days by their volume" do
        expect(described_class.call(asset_values: values, period: 2)).to eq(value: [nil, -0.625, -0.2, 200 / 600.0])
        expect(described_class.call(asset_values: values.last(2), period: 2, warmup_values: values.first(2)))
          .to eq(value: [-0.2, 200 / 600.0])
      end

      it "is zero over days without volume" do
        still = build_values([{ high: 104, low: 100, close: 103, volume: 0 }] * 2)

        expect(described_class.call(asset_values: still, period: 2)).to eq(value: [nil, 0.0])
      end
    end

    context "extreme cases" do
      context "with close at the high (all buying pressure)" do
        it "returns close to 1.0" do
          data   = Array.new(25) { { high: 102.0, low: 98.0, close: 102.0, volume: 1000 } }
          values = build_values(data)
          result = described_class.call(asset_values: values, period: 20).fetch(:value)

          expect(result.compact.last).to be_within(0.01).of(1.0)
        end
      end

      context "with close at the low (all selling pressure)" do
        it "returns close to -1.0" do
          data   = Array.new(25) { { high: 102.0, low: 98.0, close: 98.0, volume: 1000 } }
          values = build_values(data)
          result = described_class.call(asset_values: values, period: 20).fetch(:value)

          expect(result.compact.last).to be_within(0.01).of(-1.0)
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(20) { uniform_bar(100) })
        values = build_values(Array.new(5) { uniform_bar(102) })
        result = described_class.call(asset_values: values, period: 20, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
