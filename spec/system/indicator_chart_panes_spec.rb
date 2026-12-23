# frozen_string_literal: true

require "rails_helper"

# heikin_ashi, pivot_points and standard_deviation use a rack_test, checkbox-based contract
# and keep their own spec files.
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

RSpec.describe "Indicator chart panes" do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
  end

  def seed_bars(weeks_ago: 25, count: 60, high_mod: 10, low_mod: 10)
    dates = (weeks_ago.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(count)
    seed_asset_values(stock, dates) do |_date, i|
      { close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % high_mod), low: 145.0 + (i % low_mod) }
    end
  end

  it "hides every pane until its indicator is enabled", :aggregate_failures do
    seed_bars
    visit instrument_path(symbol: stock.symbol)

    panes.each { |row| expect(page).to have_css(".#{row[:pane]}-pane[hidden]", visible: :hidden) }
  end

  it "goes away without an error on a page whose body is gone" do
    seed_bars
    visit instrument_path(symbol: stock.symbol, rsi_periods: [14])
    expect(page).to have_css(".rsi-pane:not([hidden])")
    record_page_errors

    page.evaluate_async_script("document.body.remove(); setTimeout(arguments[0], 200)")

    expect(page_errors).to be_empty
  end

  panes.each do |row|
    it "renders the #{row[:label]} pane's canvas once enabled", :aggregate_failures do
      seed_bars(**row.slice(:weeks_ago, :count, :high_mod, :low_mod))
      visit instrument_path(:symbol => stock.symbol, row[:enable_param] => row[:enable_value])

      expect(page).to have_css(".#{row[:pane]}-pane:not([hidden])")
      expect(page).to have_css(".#{row[:pane]}-pane canvas[data-paned-indicator-chart-target='canvas']", visible: :all)
    end
  end
end
