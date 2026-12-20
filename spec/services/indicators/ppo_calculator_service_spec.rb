# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::PpoCalculatorService do
  def build_values(closes)
    closes.map.with_index do |close, i|
      instance_double(Assets::Value, close: close, date: i.days.ago.to_date)
    end
  end

  describe ".call" do
    context "with insufficient data" do
      it "returns all-nil arrays for fewer closes than the slow period" do
        values = build_values(Array.new(25, 100.0))
        result = described_class.call(asset_values: values)

        expect(result[:ppo]).to all(be_nil)
        expect(result[:signal]).to all(be_nil)
        expect(result[:histogram]).to all(be_nil)
      end

      it "returns empty arrays for empty input" do
        result = described_class.call(asset_values: [])

        expect(result[:ppo]).to eq([])
        expect(result[:signal]).to eq([])
        expect(result[:histogram]).to eq([])
      end
    end

    context "with sufficient data" do
      let(:closes) { Array.new(50) { |i| 100.0 + (i * 0.5) } }
      let(:values) { build_values(closes) }

      it "returns arrays the same length as asset_values" do
        result = described_class.call(asset_values: values)

        expect(result[:ppo].length).to eq(values.length)
        expect(result[:signal].length).to eq(values.length)
        expect(result[:histogram].length).to eq(values.length)
      end

      it "produces a non-nil ppo value at the tail of a rising series" do
        result = described_class.call(asset_values: values)

        expect(result[:ppo].last).not_to be_nil
      end

      it "histogram equals ppo minus signal for every non-nil triple" do
        result = described_class.call(asset_values: values)

        result[:ppo].each_with_index do |ppo_val, i|
          next if ppo_val.nil? || result[:signal][i].nil?

          expect(result[:histogram][i]).to be_within(0.0001).of(ppo_val - result[:signal][i])
        end
      end
    end
  end
end
