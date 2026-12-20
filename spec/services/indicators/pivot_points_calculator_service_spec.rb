# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::PivotPointsCalculatorService do
  describe ".call" do
    def build_values(bars)
      bars.map do |b|
        instance_double(Assets::Value,
                        high: b[:h].to_f,
                        low: b[:l].to_f,
                        close: b[:c].to_f)
      end
    end

    context "with insufficient data" do
      it "returns all nils with a single bar" do
        values = build_values([{ h: 110, l: 90, c: 100 }])
        result = described_class.call(asset_values: values)

        expect(result.values.flatten).to all(be_nil)
      end

      it "returns nil for the first bar with no warmup (guards against -1 index)" do
        values = build_values([{ h: 110, l: 90, c: 100 }, { h: 115, l: 95, c: 105 }])
        result = described_class.call(asset_values: values, warmup_values: [])

        expect(result[:p].first).to be_nil
      end
    end

    context "basic correctness" do
      let(:bars) do
        [
          { h: 110, l: 90, c: 100 },
          { h: 115, l: 95, c: 105 },
          { h: 120, l: 100, c: 110 }
        ]
      end
      let(:values) { build_values(bars) }

      it "returns the same length as asset_values" do
        result = described_class.call(asset_values: values)

        expect(result.values.map(&:length)).to all(eq(3))
      end

      context "with warmup provided" do
        it "returns a non-nil pivot for the first bar" do
          warmup = build_values([{ h: 100, l: 80, c: 90 }])
          result = described_class.call(asset_values: values, warmup_values: warmup)

          expect(result[:p].first).not_to be_nil
        end
      end
    end

    context "known-vector test" do
      it "computes pivot P correctly" do
        prev = { h: 120, l: 80, c: 100 }
        warmup = build_values([prev])
        values = build_values([{ h: 110, l: 90, c: 105 }])
        result = described_class.call(asset_values: values, warmup_values: warmup)

        expected_p = (120 + 80 + 100) / 3.0
        expect(result[:p].first).to be_within(0.001).of(expected_p)
      end

      it "computes R1 as 2P - L" do
        prev = { h: 120, l: 80, c: 100 }
        warmup = build_values([prev])
        values = build_values([{ h: 110, l: 90, c: 105 }])
        result = described_class.call(asset_values: values, warmup_values: warmup)

        p = (120 + 80 + 100) / 3.0
        expected_r1 = (2 * p) - 80
        expect(result[:r1].first).to be_within(0.001).of(expected_r1)
      end

      it "ensures R1 > P > S1" do
        warmup = build_values([{ h: 120, l: 80, c: 100 }])
        values = build_values([{ h: 110, l: 90, c: 105 }])
        result = described_class.call(asset_values: values, warmup_values: warmup)

        expect(result[:r1].first).to be > result[:p].first
        expect(result[:p].first).to be > result[:s1].first
      end
    end
  end
end
