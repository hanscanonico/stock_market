# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlerts::CurrentValues do
  let(:asset) { create(:stock) }
  let(:dates) { Array.new(6) { |i| Date.new(2026, 12, 15) + i } }

  def decimals(closes, **condition)
    seed_asset_values(asset, dates.first(closes.size)) { |_date, i| { close: closes[i] } }
    alert = build(:indicator_alert, asset: asset, indicator_kind: "sma", period: 2, **condition)
    described_class.build(alerts: [alert]).for(alert).decimals
  end

  it "asks for two decimals of a value away from its threshold" do
    expect(decimals([10, 20.5], threshold: 30)).to eq(2)
  end

  it "asks for as many as tell a value from its threshold" do
    expect(decimals([29.998, 30], threshold: 30)).to eq(3)
  end

  it "asks for as many as tell the two sides apart" do
    expect(decimals([20.002, 20, 20.002], threshold: nil, compare_kind: "sma", compare_period: 3, compare_output: "value")).to be > 2
  end
end
