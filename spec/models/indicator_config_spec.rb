# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorConfig do
  describe "#i18n_namespace" do
    it "names an indicator's translations after its kind" do
      expect(IndicatorConfig::REGISTRY.fetch(:sma).i18n_namespace).to eq("assets.show.sma")
    end
  end

  describe "#color_for" do
    it "returns the period's colour from the definition" do
      expect(IndicatorConfig::REGISTRY.fetch(:ema).color_for(200)).to eq("rgb(120, 53, 15)")
    end
  end

  it "opens on their usual setting the indicators that no guide speaks of" do
    usual = { donchian_channels: 20, trix: 14, dpo: 20, elder_ray: 13, standard_deviation: 20 }

    expect(IndicatorConfig::REGISTRY.slice(*usual.keys).transform_values(&:default_period)).to eq(usual)
  end

  describe ".grouped" do
    subject(:grouped) { described_class.grouped }

    it "starts with what a newcomer can begin with, then has seven groups in the expected order", :aggregate_failures do
      expect(grouped.keys).to eq(%i[starters trend momentum volatility volume moving_average price_representation levels])
      expect(grouped[:starters].map(&:kind)).to eq(%i[sma rsi macd bollinger_bands])
      expect(grouped.values.flatten).to match_array(IndicatorConfig::REGISTRY.values)
    end

    it "leaves out the groups that nothing given belongs to", :aggregate_failures do
      rsi, atr = IndicatorConfig::REGISTRY.fetch_values(:rsi, :atr)

      expect(described_class.grouped([rsi, atr])).to eq(starters: [rsi], volatility: [atr])
      expect(described_class.grouped([atr])).to eq(volatility: [atr])
    end

    it "puts EMA, ADX, PSAR, Ichimoku, Aroon, Supertrend, Mass Index, and Vortex in the trend group" do
      expect(grouped[:trend].map(&:kind)).to contain_exactly(
        :ema, :adx, :parabolic_sar, :ichimoku, :aroon, :supertrend, :mass_index, :vortex
      )
    end

    it "puts momentum oscillators in the momentum group" do
      expect(grouped[:momentum].map(&:kind)).to contain_exactly(
        :stochastic, :cci, :williams_r, :stochastic_rsi, :roc, :awesome_oscillator, :trix,
        :ppo, :dpo, :tsi, :ultimate_oscillator, :fisher_transform, :coppock_curve,
        :chande_momentum_oscillator, :elder_ray
      )
    end

    it "puts ATR, Keltner Channels, Donchian Channels, Standard Deviation, Chaikin Volatility, and Choppiness Index in the volatility group" do
      expect(grouped[:volatility].map(&:kind)).to contain_exactly(
        :atr, :keltner_channels, :donchian_channels, :standard_deviation, :chaikin_volatility,
        :choppiness_index
      )
    end

    it "puts OBV, MFI, VWAP, CMF, ADL, Force Index, Klinger, and Chaikin Oscillator in the volume group" do
      expect(grouped[:volume].map(&:kind)).to contain_exactly(
        :obv, :mfi, :vwap, :cmf, :adl, :force_index, :klinger, :chaikin_oscillator
      )
    end

    it "puts WMA, HMA, DEMA, TEMA, and KAMA in the moving_average group" do
      expect(grouped[:moving_average].map(&:kind)).to contain_exactly(:wma, :hma, :dema, :tema, :kama)
    end

    it "puts Heikin-Ashi in the price_representation group" do
      expect(grouped[:price_representation].map(&:kind)).to contain_exactly(:heikin_ashi)
    end

    it "puts Pivot Points in the levels group" do
      expect(grouped[:levels].map(&:kind)).to contain_exactly(:pivot_points)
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

  describe "#takes_period?" do
    it "is true for an indicator with selectable periods" do
      expect(IndicatorConfig::REGISTRY[:sma].takes_period?).to be true
    end

    it "is false for an indicator with no periods" do
      expect(IndicatorConfig::REGISTRY[:obv].takes_period?).to be false
    end

    it "is false where the listed period is only a chart placeholder" do
      expect(IndicatorConfig::REGISTRY[:macd].takes_period?).to be false
      expect(IndicatorConfig::REGISTRY[:macd].selectable_periods).to eq([])
    end
  end

  describe "#resolve_params" do
    subject(:ichimoku) { IndicatorConfig::REGISTRY[:ichimoku] }

    it "falls back to the declared defaults" do
      expect(ichimoku.resolve_params).to eq({ tenkan: 9, kijun: 26, senkou_b: 52 })
    end

    it "gives an emptied setting its declared default" do
      expect(ichimoku.resolve_params({ "tenkan" => "", "kijun" => " " })).to include(tenkan: 9, kijun: 26)
    end

    it "gives a value that can't be drawn its declared default", :aggregate_failures do
      expect(ichimoku.resolve_params({ "tenkan" => "0", "kijun" => "-5", "senkou_b" => "abc" })).to eq(ichimoku.resolve_params)
      expect(IndicatorConfig::REGISTRY[:parabolic_sar].resolve_params({ "step" => "-0.5" })).to include(step: 0.02)
    end

    it "caps a value past any history" do
      expect(ichimoku.resolve_params({ "tenkan" => "9" * 30 })).to include(tenkan: 30_000)
    end

    it "casts string-keyed values to the declared types" do
      expect(ichimoku.resolve_params({ "tenkan" => "7" })).to include(tenkan: 7)
      expect(IndicatorConfig::REGISTRY[:parabolic_sar].resolve_params({ "step" => "0.05" })).to include(step: 0.05)
    end

    it "drops undeclared keys" do
      expect(ichimoku.resolve_params({ "smuggled" => "1" })).not_to have_key(:smuggled)
    end

    it "is empty for an indicator without params" do
      expect(IndicatorConfig::REGISTRY[:sma].resolve_params({ "period" => "5" })).to eq({})
    end
  end

  describe "#warmup_rows" do
    it "scales with the period for a smoothed indicator" do
      config = IndicatorConfig::REGISTRY[:ema]

      expect(config.warmup_rows(period: 200)).to eq(500)
      expect(config.warmup_rows(period: 20)).to eq(50)
    end

    it "stays fixed for an indicator that takes no period" do
      config = IndicatorConfig::REGISTRY[:macd]

      expect(config.warmup_rows(period: 500)).to eq(config.warmup_rows)
    end

    it "stops at the cap for a setting of any size" do
      huge = { "senkou_b" => (10**20).to_s, "ema_period" => (10**20).to_s, "atr_period" => (10**20).to_s }

      %i[ichimoku keltner_channels supertrend].each do |kind|
        expect(IndicatorConfig::REGISTRY[kind].warmup_rows(params: huge)).to eq(IndicatorConfig::MAX_WARMUP_ROWS)
      end
    end
  end

  describe "#rows_needed" do
    it "adds the period, warmup and buffer" do
      expect(IndicatorConfig::REGISTRY[:rsi].rows_needed(period: 14)).to eq(14 + 112 + IndicatorConfig::ROW_BUFFER)
    end

    it "fits the longest indicator inside the full window" do
      expect(IndicatorConfig::REGISTRY[:tema].rows_needed(period: 200)).to eq(200 + 800 + IndicatorConfig::ROW_BUFFER)
    end

    it "ignores a period the indicator does not take" do
      config = IndicatorConfig::REGISTRY[:macd]

      expect(config.rows_needed(period: 500)).to eq(config.rows_needed)
    end

    it "uses the full window for an indicator that never settles" do
      expect(IndicatorConfig::REGISTRY[:obv].rows_needed).to eq(IndicatorConfig::FULL_WINDOW)
    end

    it "derives warmup from the resolved params" do
      config = IndicatorConfig::REGISTRY[:supertrend]

      expect(config.rows_needed(params: { "atr_period" => "20" })).to be > config.rows_needed
    end

    it "waits for the slower of the Keltner channels' two averages" do
      config = IndicatorConfig::REGISTRY[:keltner_channels]

      expect(config.warmup_rows(params: { "ema_period" => "50", "atr_period" => "10" })).to eq(200)
      expect(config.warmup_rows(params: { "ema_period" => "20", "atr_period" => "30" })).to eq(240)
    end

    it "never exceeds the full window" do
      config = IndicatorConfig::REGISTRY[:ichimoku]

      expect(config.rows_needed(params: { "senkou_b" => "100000" })).to eq(IndicatorConfig::FULL_WINDOW)
    end
  end

  describe "#alert_outputs" do
    it "leaves out lagging outputs" do
      outputs = IndicatorConfig::REGISTRY[:ichimoku].alert_outputs

      expect(outputs.keys).to contain_exactly("tenkan", "kijun", "senkou_a", "senkou_b")
    end

    it "keeps every output of an indicator with none lagging" do
      expect(IndicatorConfig::REGISTRY[:macd].alert_outputs.keys).to contain_exactly("macd", "signal", "histogram")
    end
  end
end
