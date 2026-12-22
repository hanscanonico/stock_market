# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::MacdCalculatorService do
  def build_values(closes)
    closes.map.with_index do |close, i|
      instance_double(Assets::Value, close: close, date: i.days.ago.to_date)
    end
  end

  def match_floats(values) = match(values.map { |value| be_within(1e-9).of(value) })

  it_behaves_like "a signal line oscillator", :macd

  describe ".call" do
    # After 33 days at 100, closes of 451 and 180 take the fast average to 154 and 158, the slow one to 126 and 130.
    it "gives the figures worked out by hand for a jump after a flat stretch" do
      result = described_class.call(asset_values: build_values(Array.new(33, 100) + [451, 180]))
      line = [28.0, 28.0]
      signal = [line[0] / 9, (0.8 * line[0] / 9) + (0.2 * line[1])]

      expect(result.transform_values { |series| series.last(2) })
        .to match(macd: match_floats(line), signal: match_floats(signal),
                  histogram: match_floats(line.zip(signal).map { |value, average| value - average }))
    end

    context "with insufficient data" do
      it "returns all-nil arrays for fewer closes than the slow period" do
        values = build_values(Array.new(25, 100.0))
        result = described_class.call(asset_values: values)

        expect(result[:macd]).to all(be_nil)
        expect(result[:signal]).to all(be_nil)
        expect(result[:histogram]).to all(be_nil)
      end

      it "returns empty arrays for empty input" do
        result = described_class.call(asset_values: [])

        expect(result[:macd]).to eq([])
        expect(result[:signal]).to eq([])
        expect(result[:histogram]).to eq([])
      end
    end

    context "with sufficient data (no warmup)" do
      let(:closes) { Array.new(50) { |i| 100.0 + (i * 0.5) } }
      let(:values) { build_values(closes) }

      it "returns arrays the same length as asset_values" do
        result = described_class.call(asset_values: values)

        expect(result[:macd].length).to eq(values.length)
        expect(result[:signal].length).to eq(values.length)
        expect(result[:histogram].length).to eq(values.length)
      end

      it "has leading nils in macd before SLOW - 1 positions" do
        result = described_class.call(asset_values: values)

        expect(result[:macd].first(Indicators::MacdCalculatorService::SLOW - 1)).to all(be_nil)
      end

      it "has non-nil macd values after SLOW positions" do
        result = described_class.call(asset_values: values)

        expect(result[:macd].last).not_to be_nil
      end

      it "histogram equals macd minus signal for every non-nil triple" do
        result = described_class.call(asset_values: values)

        result[:macd].each_with_index do |macd_val, i|
          next if macd_val.nil? || result[:signal][i].nil?

          expect(result[:histogram][i]).to be_within(0.0001).of(macd_val - result[:signal][i])
        end
      end
    end

    context "with warmup_values" do
      it "returns the same length as asset_values" do
        warmup = build_values(Array.new(34) { |i| 90.0 + i })
        values = build_values(Array.new(10) { |i| 124.0 + i })
        result = described_class.call(asset_values: values, warmup_values: warmup)

        expect(result[:macd].length).to eq(values.length)
      end

      it "shifts first non-nil macd index earlier compared to without warmup" do
        closes = Array.new(50) { |i| 100.0 + (i * 0.3) }
        values = build_values(closes)

        without_warmup = described_class.call(asset_values: values)
        first_without = without_warmup[:macd].index { |v| !v.nil? }

        warmup = build_values(Array.new(34) { |i| 60.0 + i })
        with_warmup = described_class.call(asset_values: values, warmup_values: warmup)
        first_with  = with_warmup[:macd].index { |v| !v.nil? }

        expect(first_with).to be < first_without
      end

      it "histogram equals macd minus signal for non-nil triples" do
        warmup = build_values(Array.new(34) { |i| 90.0 + i })
        values = build_values(Array.new(20) { |i| 124.0 + (i * 0.4) })
        result = described_class.call(asset_values: values, warmup_values: warmup)

        result[:macd].each_with_index do |macd_val, i|
          next if macd_val.nil? || result[:signal][i].nil?

          expect(result[:histogram][i]).to be_within(0.0001).of(macd_val - result[:signal][i])
        end
      end
    end
  end
end
