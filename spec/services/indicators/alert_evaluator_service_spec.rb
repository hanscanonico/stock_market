# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::AlertEvaluatorService do
  let(:asset)  { create(:stock) }
  let(:user)   { create(:user) }

  # Price kind returns closes directly — gives full control over the series.
  def make_values(closes)
    closes.map { |c| instance_double(Assets::Value, close: c, high: c + 1, low: c - 1, volume: 1000) }
  end

  def price_alert(comparator:, threshold: nil, compare_kind: nil, compare_period: nil, compare_output: nil)
    build(:indicator_alert,
          user: user, asset: asset,
          indicator_kind: "price", period: nil, output: "value",
          comparator: comparator,
          threshold: threshold,
          compare_kind: compare_kind,
          compare_period: compare_period,
          compare_output: compare_output)
  end

  describe "threshold comparisons" do
    context "crosses_above" do
      context "series crosses threshold from below" do
        it "triggers" do
          alert  = price_alert(comparator: "crosses_above", threshold: 70.0)
          result = described_class.call(alert: alert, asset_values: make_values([60.0, 75.0]))
          expect(result[:triggered]).to be true
          expect(result[:value]).to eq(75.0)
        end
      end

      context "series was already above" do
        it "does not trigger" do
          alert  = price_alert(comparator: "crosses_above", threshold: 70.0)
          result = described_class.call(alert: alert, asset_values: make_values([71.0, 75.0]))
          expect(result[:triggered]).to be false
        end
      end

      context "series crosses downward" do
        it "does not trigger" do
          alert  = price_alert(comparator: "crosses_above", threshold: 70.0)
          result = described_class.call(alert: alert, asset_values: make_values([75.0, 65.0]))
          expect(result[:triggered]).to be false
        end
      end
    end

    context "crosses_below" do
      context "series crosses threshold from above" do
        it "triggers" do
          alert  = price_alert(comparator: "crosses_below", threshold: 30.0)
          result = described_class.call(alert: alert, asset_values: make_values([35.0, 25.0]))
          expect(result[:triggered]).to be true
        end
      end

      context "series was already below" do
        it "does not trigger" do
          alert  = price_alert(comparator: "crosses_below", threshold: 30.0)
          result = described_class.call(alert: alert, asset_values: make_values([25.0, 20.0]))
          expect(result[:triggered]).to be false
        end
      end
    end

    context "is_above" do
      context "current value is above threshold" do
        it "triggers" do
          alert  = price_alert(comparator: "is_above", threshold: 70.0)
          result = described_class.call(alert: alert, asset_values: make_values([60.0, 75.0]))
          expect(result[:triggered]).to be true
        end
      end

      context "current value is below threshold" do
        it "does not trigger" do
          alert  = price_alert(comparator: "is_above", threshold: 70.0)
          result = described_class.call(alert: alert, asset_values: make_values([60.0, 65.0]))
          expect(result[:triggered]).to be false
        end
      end
    end

    context "is_below" do
      context "current value is below threshold" do
        it "triggers" do
          alert  = price_alert(comparator: "is_below", threshold: 30.0)
          result = described_class.call(alert: alert, asset_values: make_values([35.0, 25.0]))
          expect(result[:triggered]).to be true
        end
      end

      context "current value is above threshold" do
        it "does not trigger" do
          alert  = price_alert(comparator: "is_below", threshold: 30.0)
          result = described_class.call(alert: alert, asset_values: make_values([35.0, 40.0]))
          expect(result[:triggered]).to be false
        end
      end
    end
  end

  describe "series-vs-series comparison" do
    it "triggers price is_above SMA on a rising series" do
      # 60 rising bars — price is above the lagging SMA at the end
      values = (1..60).map do |i|
        instance_double(Assets::Value, close: 50.0 + i, high: 51.0 + i, low: 49.0 + i, volume: 1000)
      end
      alert = build(:indicator_alert,
                    user: user, asset: asset,
                    indicator_kind: "price", period: nil, output: "value",
                    comparator: "is_above",
                    threshold: nil,
                    compare_kind: "sma", compare_period: 50, compare_output: "value")
      result = described_class.call(alert: alert, asset_values: values)
      expect(result[:triggered]).to be true
    end
  end

  describe "insufficient data" do
    context "only one data point" do
      it "returns not triggered" do
        alert  = price_alert(comparator: "crosses_above", threshold: 70.0)
        result = described_class.call(alert: alert, asset_values: make_values([75.0]))
        expect(result[:triggered]).to be false
        expect(result[:value]).to be_nil
      end
    end

    context "empty data" do
      it "returns not triggered" do
        alert  = price_alert(comparator: "is_above", threshold: 70.0)
        result = described_class.call(alert: alert, asset_values: [])
        expect(result[:triggered]).to be false
      end
    end
  end
end
