# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlerts::ValuesNow do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:today) { Date.new(2026, 12, 23) }
  let(:asset) { create(:stock, symbol: "AAPL", currency: "USD") }
  let(:closes) { Array.new(200) { |i| (100 + (10 * Math.sin(i / 5.0)) + (i % 3)).round(2) } }

  # A Wednesday at noon in New York, after Tuesday's close.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(asset, Array.new(200) { |i| today - 200 + i }) { |_, i| { close: closes[i] } }
    asset.refresh_price_cache!
  end

  def alert(**) = create(:indicator_alert, asset: asset, user: create(:user, :pro), **)

  def values(*alerts)
    now = described_class.build(alerts: alerts, list: LiveQuotes::PriceList.new([asset]))
    alerts.map { |given| now.for(given)&.sides&.map(&:value) }
  end

  def quoted_at(price, **) = publish(live_quote("AAPL", price: price, previous_close: closes.last, **))

  it "gives the values that a close at the current price would give", :aggregate_failures do
    rsi = alert(indicator_kind: "rsi", period: 14, threshold: 30)
    cross = alert(indicator_kind: "ema", period: 20, threshold: nil, compare_kind: "price", compare_output: "value")
    quoted_at(97.123456)
    now = values(rsi, cross)

    expect(now.last.first).to eq(97.1235)
    seed_asset_values(asset, [today]) { { close: 97.123456 } }
    stored = IndicatorAlerts::CurrentValues.build(alerts: [rsi, cross])
    expect(now).to eq([rsi, cross].map { |given| stored.for(given).sides.map(&:value) })
  end

  it "says nothing of an indicator that needs the day's volume, on either side", :aggregate_failures do
    quoted_at(97.5)

    expect(values(alert(indicator_kind: "mfi", period: 14, threshold: 20))).to eq([nil])
    expect(values(alert(indicator_kind: "sma", period: 20, threshold: nil, compare_kind: "vwap", compare_output: "value"))).to eq([nil])
  end

  it "gives the value that the day's high and low make, and nothing without them", :aggregate_failures do
    lowest = alert(indicator_kind: "donchian_channels", period: 20, output: "lower", threshold: 50)
    quoted_at(97.5)
    expect(values(lowest)).to eq([nil])

    quoted_at(97.5, low: 71.25, high: 98.0)
    expect(values(lowest)).to eq([[71.25]])
  end

  it "says nothing without a price newer than the last close, nor on the day of a split", :aggregate_failures do
    rsi = alert(indicator_kind: "rsi", period: 14, threshold: 30)
    expect(values(rsi)).to eq([nil])

    publish(live_quote("AAPL", price: 10.0, previous_close: closes.last / 10))
    expect(values(rsi)).to eq([nil])
  end
end
