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

    it "returns exactly three groups" do
      expect(grouped.keys).to eq(%i[trend momentum volatility])
    end

    it "puts SMA, EMA, and ADX in the trend group" do
      expect(grouped[:trend].map(&:kind)).to contain_exactly(:sma, :ema, :adx)
    end

    it "puts RSI, MACD, and Stochastic in the momentum group" do
      expect(grouped[:momentum].map(&:kind)).to contain_exactly(:rsi, :macd, :stochastic)
    end

    it "puts Bollinger Bands and ATR in the volatility group" do
      expect(grouped[:volatility].map(&:kind)).to contain_exactly(:bollinger_bands, :atr)
    end
  end

  describe "REGISTRY group assignments" do
    {
      sma: :trend, ema: :trend, adx: :trend,
      rsi: :momentum, macd: :momentum, stochastic: :momentum,
      bollinger_bands: :volatility, atr: :volatility
    }.each do |kind, expected_group|
      it "assigns #{kind} to the #{expected_group} group" do
        expect(IndicatorConfig::REGISTRY[kind].group).to eq(expected_group)
      end
    end
  end
end
