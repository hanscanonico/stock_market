# frozen_string_literal: true

require "rails_helper"

# Drives the shared "an indicator chart pane" contract (see
# spec/support/shared_examples/indicator_chart_pane.rb) across every indicator that
# renders as a hidden/visible chart pane on the instrument page. Replaces the 30
# near-identical *_chart_controller_spec.rb files that each copy-pasted this contract
# for a single indicator. heikin_ashi, pivot_points and standard_deviation use a
# different (rack_test, checkbox-based) contract and stay in their own spec files.
panes = [
  { pane: "adl", label: "ADL", enable_param: :adl_enabled, enable_value: "1" },
  { pane: "adx", label: "ADX", enable_param: :adx_periods, enable_value: [14] },
  { pane: "aroon", label: "Aroon", enable_param: :aroon_periods, enable_value: [25] },
  { pane: "atr", label: "ATR", enable_param: :atr_periods, enable_value: [14] },
  { pane: "awesome-oscillator", label: "Awesome Oscillator", enable_param: :awesome_oscillator_enabled,
    enable_value: "1" },
  { pane: "cci", label: "CCI", enable_param: :cci_periods, enable_value: [20] },
  { pane: "chaikin-oscillator", label: "Chaikin Oscillator", enable_param: :chaikin_oscillator_enabled,
    enable_value: "1" },
  { pane: "chaikin-volatility", label: "Chaikin Volatility", enable_param: :chaikin_volatility_enabled,
    enable_value: "1" },
  { pane: "chande-momentum-oscillator", label: "Chande Momentum Oscillator",
    enable_param: :chande_momentum_oscillator_periods, enable_value: [14] },
  { pane: "choppiness-index", label: "Choppiness Index", enable_param: :choppiness_index_periods,
    enable_value: [14] },
  { pane: "cmf", label: "CMF", enable_param: :cmf_periods, enable_value: [20] },
  { pane: "coppock-curve", label: "Coppock Curve", enable_param: :coppock_curve_enabled, enable_value: "1" },
  { pane: "dpo", label: "DPO", enable_param: :dpo_periods, enable_value: [20] },
  { pane: "elder-ray", label: "Elder Ray", enable_param: :elder_ray_periods, enable_value: [13] },
  { pane: "fisher-transform", label: "Fisher Transform", enable_param: :fisher_transform_periods,
    enable_value: [10] },
  { pane: "force-index", label: "Force Index", enable_param: :force_index_periods, enable_value: [13] },
  { pane: "klinger", label: "Klinger", enable_param: :klinger_enabled, enable_value: "1" },
  { pane: "mass-index", label: "Mass Index", enable_param: :mass_index_enabled, enable_value: "1",
    high_mod: 5, low_mod: 3 },
  { pane: "mfi", label: "MFI", enable_param: :mfi_periods, enable_value: [14] },
  { pane: "obv", label: "OBV", enable_param: :obv_enabled, enable_value: "1" },
  { pane: "ppo", label: "PPO", enable_param: :ppo_periods, enable_value: [26] },
  { pane: "roc", label: "ROC", enable_param: :roc_periods, enable_value: [14] },
  { pane: "standard-deviation", label: "Standard Deviation", enable_param: :standard_deviation_periods,
    enable_value: [20] },
  { pane: "stochastic", label: "Stochastic", enable_param: :stochastic_periods, enable_value: [14] },
  { pane: "stochastic-rsi", label: "Stochastic RSI", enable_param: :stochastic_rsi_periods, enable_value: [14] },
  { pane: "trix", label: "TRIX", enable_param: :trix_periods, enable_value: [14] },
  { pane: "tsi", label: "TSI", enable_param: :tsi_enabled, enable_value: "1", weeks_ago: 40, count: 120 },
  { pane: "ultimate-oscillator", label: "Ultimate Oscillator", enable_param: :ultimate_oscillator_enabled,
    enable_value: "1", count: 80 },
  { pane: "vortex", label: "Vortex", enable_param: :vortex_periods, enable_value: [14] },
  { pane: "williams-r", label: "Williams %R", enable_param: :williams_r_periods, enable_value: [14] }
].freeze

panes.each do |row|
  RSpec.describe "#{row[:label]} chart controller", type: :system do
    it_behaves_like "an indicator chart pane",
                    pane: row[:pane],
                    enable_param: row[:enable_param],
                    enable_value: row[:enable_value],
                    weeks_ago: row.fetch(:weeks_ago, 25),
                    count: row.fetch(:count, 60),
                    high_mod: row.fetch(:high_mod, 10),
                    low_mod: row.fetch(:low_mod, 10)
  end
end
