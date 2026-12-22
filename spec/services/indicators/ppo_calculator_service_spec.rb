# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::PpoCalculatorService do
  def build_values(closes)
    closes.map.with_index do |close, i|
      instance_double(Assets::Value, close: close, date: i.days.ago.to_date)
    end
  end

  def match_floats(values) = match(values.map { |value| be_within(1e-9).of(value) })

  it_behaves_like "a signal line oscillator", :ppo

  describe ".call" do
    # After 33 days at 100, closes of 451 and 180 take the fast average to 154 and 158, the slow one to 126 and 130.
    it "gives the figures worked out by hand for a jump after a flat stretch" do
      result = described_class.call(asset_values: build_values(Array.new(33, 100) + [451, 180]))
      line = [200 / 9.0, 280 / 13.0]
      signal = [line[0] / 9, (0.8 * line[0] / 9) + (0.2 * line[1])]

      expect(result.transform_values { |series| series.last(2) })
        .to match(ppo: match_floats(line), signal: match_floats(signal),
                  histogram: match_floats(line.zip(signal).map { |value, average| value - average }))
    end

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

    context "with a slow average of zero" do
      let(:closes) { Array.new(30, 0.0) + Array.new(50) { |i| 1.0 + i } }
      let(:result) { described_class.call(warmup_values: build_values(closes.first(28)), asset_values: build_values(closes.drop(28))) }

      it "leaves the line blank while the slow average is zero" do
        expect(result[:ppo].first(2)).to eq([nil, nil])
        expect(result[:ppo][2]).to be_a(Float)
      end

      it "returns every output as the full-history run from the first visible bar" do
        full = described_class.call(asset_values: build_values(closes))

        expect(result).to eq(full.transform_values { |series| series.drop(28) })
      end
    end
  end
end
