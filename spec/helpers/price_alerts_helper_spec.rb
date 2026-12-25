# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlertsHelper do
  include_context "with live quotes"

  let(:coin) { create(:crypto, symbol: "USTC-USD", currency: "USD") }

  def alert_at(price) = build(:price_alert, asset: coin, price: BigDecimal(price))

  it "names the price an alert waits for with all its digits", :aggregate_failures do
    expect(helper.price_alert_price(alert_at("0.00004567"))).to eq("$0.00004567")
    expect(helper.price_alert_price(alert_at("0.0034"))).to eq("$0.0034")
    expect(helper.price_alert_price(alert_at("2.00015"))).to eq("$2.00015")
    expect(helper.price_alert_price(alert_at("350"))).to eq("$350.00")
  end

  it "names a level of a coin under a cent as the alert set there does", :aggregate_failures do
    publish(live_quote("USTC-USD", price: 0.00315733, previous_close: 0.0031))
    live = LiveQuotes::InstrumentPrice.build(asset: coin)
    levels = helper.price_alert_levels(live)

    expect(levels.map(&:price)).to eq([0.003473, 0.003315, 0.002999, 0.002842])
    levels.each do |level|
      expect(helper.price_alert_level_link(live, level, nil)).to include(helper.price_alert_price(alert_at(level.price.to_s)))
    end
  end

  it "names no level between two prices of a penny stock" do
    publish(live_quote("USTC-USD", price: 0.0001, previous_close: 0.0001))

    expect(helper.price_alert_levels(LiveQuotes::InstrumentPrice.build(asset: coin))).to be_empty
  end
end
