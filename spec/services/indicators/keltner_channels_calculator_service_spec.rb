# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::KeltnerChannelsCalculatorService do
  describe ".call" do
    def rows(result)
      result.values.transpose.map { |row| result.keys.zip(row).to_h }
    end

    def build_values(highs, lows, closes)
      highs.each_with_index.map do |high, i|
        instance_double(Assets::Value, high: high.to_f, low: lows[i].to_f, close: closes[i].to_f)
      end
    end

    context "basic correctness" do
      it "returns the same number of entries as asset_values" do
        highs  = Array.new(30) { |i| 105 + (i % 5) }
        lows   = Array.new(30) { |i| 95 + (i % 5) }
        closes = Array.new(30) { |i| 100 + (i % 5) }
        values = build_values(highs, lows, closes)
        result = described_class.call(asset_values: values, params: { ema_period: 5, atr_period: 3, multiplier: 2.0 })

        expect(result.values.map(&:size)).to all(eq(30))
      end

      it "returns nil until enough data for EMA and ATR" do
        highs  = Array.new(30) { |i| 105 + (i % 5) }
        lows   = Array.new(30) { |i| 95 + (i % 5) }
        closes = Array.new(30) { |i| 100 + (i % 5) }
        values = build_values(highs, lows, closes)
        result = described_class.call(asset_values: values, params: { ema_period: 20, atr_period: 10, multiplier: 2.0 })

        expect(result[:middle].first(19)).to all(be_nil)
      end

      context "channel is non-zero" do
        it "produces upper > middle > lower" do
          highs  = Array.new(30) { |i| 105 + (i % 5) }
          lows   = Array.new(30) { |i| 95 + (i % 5) }
          closes = Array.new(30) { |i| 100 + (i % 5) }
          values = build_values(highs, lows, closes)
          result = described_class.call(asset_values: values, params: { ema_period: 5, atr_period: 3, multiplier: 2.0 })

          rows(result).reject { |band| band[:upper].nil? }.each do |band|
            expect(band[:upper]).to be > band[:middle]
            expect(band[:middle]).to be > band[:lower]
          end
        end
      end
    end
  end
end
