# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorConfig do
  describe ".ungrouped_configs" do
    context "when every indicator has a group" do
      it "returns an empty array" do
        expect(IndicatorConfig.ungrouped_configs).to be_empty
      end
    end
  end

  describe ".grouped_configs" do
    subject(:grouped) { IndicatorConfig.grouped_configs }

    it "returns exactly four groups" do
      expect(grouped.keys).to eq(%i[trend momentum volatility volume])
    end

    it "puts SMA, EMA, ADX, PSAR, Ichimoku, and Aroon in the trend group" do
      expect(grouped[:trend].map(&:kind)).to contain_exactly(:sma, :ema, :adx, :parabolic_sar, :ichimoku, :aroon)
    end

    it "puts RSI, MACD, Stochastic, CCI, Williams %R, and Stochastic RSI in the momentum group" do
      expect(grouped[:momentum].map(&:kind)).to contain_exactly(:rsi, :macd, :stochastic, :cci, :williams_r, :stochastic_rsi)
    end

    it "puts Bollinger Bands, ATR, and Keltner Channels in the volatility group" do
      expect(grouped[:volatility].map(&:kind)).to contain_exactly(:bollinger_bands, :atr, :keltner_channels)
    end

    it "puts OBV, MFI, and VWAP in the volume group" do
      expect(grouped[:volume].map(&:kind)).to contain_exactly(:obv, :mfi, :vwap)
    end
  end

  describe "REGISTRY group assignments" do
    {
      sma: :trend, ema: :trend, adx: :trend, parabolic_sar: :trend, ichimoku: :trend, aroon: :trend,
      rsi: :momentum, macd: :momentum, stochastic: :momentum, cci: :momentum,
      williams_r: :momentum, stochastic_rsi: :momentum,
      bollinger_bands: :volatility, atr: :volatility, keltner_channels: :volatility,
      obv: :volume, mfi: :volume, vwap: :volume
    }.each do |kind, expected_group|
      it "assigns #{kind} to the #{expected_group} group" do
        expect(IndicatorConfig::REGISTRY[kind].group).to eq(expected_group)
      end
    end
  end

  describe "#params" do
    it "returns empty hash for indicators with no params" do
      expect(IndicatorConfig::REGISTRY[:sma].params).to eq({})
    end

    it "returns params hash for PSAR" do
      expect(IndicatorConfig::REGISTRY[:parabolic_sar].params).to eq({ step: 0.02, max: 0.2 })
    end

    it "returns params hash for Ichimoku" do
      expect(IndicatorConfig::REGISTRY[:ichimoku].params).to eq({ tenkan: 9, kijun: 26, senkou_b: 52 })
    end
  end

  describe "#period_free?" do
    it "returns true for OBV" do
      expect(IndicatorConfig::REGISTRY[:obv].period_free?).to be true
    end

    it "returns true for PSAR" do
      expect(IndicatorConfig::REGISTRY[:parabolic_sar].period_free?).to be true
    end

    it "returns true for Ichimoku" do
      expect(IndicatorConfig::REGISTRY[:ichimoku].period_free?).to be true
    end

    it "returns false for SMA" do
      expect(IndicatorConfig::REGISTRY[:sma].period_free?).to be false
    end

    it "returns false for MFI" do
      expect(IndicatorConfig::REGISTRY[:mfi].period_free?).to be false
    end
  end
end
