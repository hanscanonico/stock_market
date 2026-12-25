# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::ValuesNow do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:asset) { create(:stock, symbol: "AAPL", currency: "USD") }

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  def seed(closes)
    seed_asset_values(asset, Array.new(closes.size) { |i| Date.new(2026, 12, 22) - (closes.size - 1 - i) }) { |_date, i| { close: closes[i] } }
    asset.refresh_price_cache!
  end

  def value_now(price, previous_close: 100.0, **condition)
    publish(live_quote("AAPL", price: price, previous_close: previous_close))
    criteria = ScreenerCriteria.new(indicator_kind: "sma", period: 5, output: "value", **condition)
    described_class.build(criteria: criteria, list: LiveQuotes::PriceList.new([asset.reload])).for(asset)
  end

  it "never rounds a value onto its threshold", :aggregate_failures do
    seed(Array.new(30, 100.0))

    expect(value_now(100.01, comparator: "is_below", threshold: 100)).to have_attributes(digits: 3, holds: false)
    expect(value_now(99.99, comparator: "is_below", threshold: 100)).to have_attributes(digits: 3, holds: true)
    expect(value_now(110.0, comparator: "is_below", threshold: 100)).to have_attributes(value: 102.0, digits: 2, holds: false)
  end

  it "gives four digits of a value under ten cents, without needless zeros", :aggregate_failures do
    seed(Array.new(30, 0.0032))
    values = [0.0033, 0.0032].map { |price| value_now(price, previous_close: 0.0032, comparator: "is_below", threshold: 1) }

    expect(values.map(&:value)).to match([be_within(1e-9).of(0.00322), be_within(1e-9).of(0.0032)])
    expect(values.map(&:digits)).to eq([5, 4])
  end

  it "compares with the price of the moment", :aggregate_failures do
    seed(Array.new(30, 100.0))
    below_price = { comparator: "crosses_below", compare_kind: "price", compare_output: "value" }

    expect(value_now(105.0, **below_price)).to have_attributes(value: 101.0, holds: true)
    expect(value_now(95.0, **below_price)).to have_attributes(value: 99.0, holds: false)
  end

  it "has nothing to say without enough closes" do
    seed([100.0, 100.0])

    expect(value_now(105.0, comparator: "is_below", threshold: 100)).to be_nil
  end
end
