# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::MfiCalculatorService do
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

    def uniform_bar(price, volume)
      { high: price + 1, low: price - 1, close: price, volume: volume }
    end

    context "with insufficient data" do
      it "returns all nils for fewer bars than period + 1" do
        values = build_values(Array.new(3) { uniform_bar(100, 1000) })
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result).to all(be_nil)
      end

      it "returns an empty array for empty input" do
        result = described_class.call(asset_values: [], period: 14).fetch(:value)

        expect(result).to eq([])
      end
    end

    context "basic correctness" do
      it "returns values in the 0-100 range" do
        closes = [100, 102, 101, 103, 105, 104, 106, 108, 107, 109, 110, 108, 111, 112, 113, 115]
        values = build_values(closes.map { |c| uniform_bar(c, 1000) })
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.compact).to be_present.and all(be_between(0, 100))
      end

      it "returns nil before period bars are available" do
        closes = (1..20).map { |i| 100.0 + (i % 3) }
        values = build_values(closes.map { |c| uniform_bar(c, 1000) })
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.first(14)).to all(be_nil)
      end

      it "returns a non-nil value for a trending price series" do
        closes = (1..20).map { |i| 100.0 + i }
        values = build_values(closes.map { |c| uniform_bar(c, 1000) })
        result = described_class.call(asset_values: values, period: 14).fetch(:value)

        expect(result.last).not_to be_nil
      end
    end

    it "weighs each day's typical price by its volume" do
      bars = [[10, 700], [11, 100], [10, 300], [12, 100]].map do |typical, volume|
        { high: typical + 3, low: typical - 1, close: typical - 2, volume: volume }
      end
      result = described_class.call(asset_values: build_values(bars), period: 3).fetch(:value)

      money_in = (11 * 100) + (12 * 100)
      money_out = 10 * 300
      expect(result.last).to be_within(0.001).of(100.0 * money_in / (money_in + money_out))
    end

    context "extreme cases" do
      context "with all money flow positive" do
        it "returns 100" do
          closes = Array.new(16) { |i| 100.0 + i }
          values = build_values(closes.map { |c| uniform_bar(c, 1000) })
          result = described_class.call(asset_values: values, period: 14).fetch(:value)

          expect(result.compact.last).to be_within(0.01).of(100.0)
        end
      end

      context "with all money flow negative" do
        it "returns 0" do
          closes = Array.new(16) { |i| 100.0 - i }
          values = build_values(closes.map { |c| uniform_bar(c, 1000) })
          result = described_class.call(asset_values: values, period: 14).fetch(:value)

          expect(result.compact.last).to be_within(0.01).of(0.0)
        end
      end
    end

    context "with warmup values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(14) { uniform_bar(100, 1000) })
        values = build_values(Array.new(5) { uniform_bar(102, 1000) })

        result = described_class.call(asset_values: values, period: 14, warmup_values: warmup).fetch(:value)

        expect(result.length).to eq(5)
      end
    end
  end
end
