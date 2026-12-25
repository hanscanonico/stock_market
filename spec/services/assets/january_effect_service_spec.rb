# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::JanuaryEffectService do
  include ActiveSupport::Testing::TimeHelpers

  let(:small) { create(:index, symbol: "^RUT") }
  let(:large) { create(:index, symbol: "^GSPC") }

  # One close at the end of each month from +start+, then one on +tail+.
  def seed(asset, closes, start: Date.new(2023, 12, 1), tail: nil)
    days = closes.each_index.map { |i| (start >> i).end_of_month }
    seed_asset_values(asset, [*days, tail].compact) { |_date, i| { close: closes[i] || closes.last } }
  end

  def call = described_class.call(small: "^RUT", large: "^GSPC")

  before { travel_to(Time.utc(2025, 3, 10, 9)) }

  it "compares both indexes in each January, then averages each month of the calendar", :aggregate_failures do
    seed(small, [100.0, 110.0, *([110.0] * 11), 104.5, 209.0], tail: Date.new(2025, 3, 7))
    seed(large, [100.0, 104.0, *([104.0] * 11), 106.6, 106.6], tail: Date.new(2025, 3, 7))
    january, february = call.averages.values_at(1, 2)

    expect(call.last_date).to eq(Date.new(2025, 3, 7))
    expect(call.januaries.map { |month| [month.first_day.year, month.small.round(1), month.large.round(1), month.gap] }).to eq([[2024, 10.0, 4.0, 6.0], [2025, -5.0, 2.5, -7.5]])
    expect(january).to have_attributes(total: 2, ahead: 1, small: 2.5, large: 3.25, gap: -0.75, ahead_share: 50.0)
    expect(february).to have_attributes(total: 2, ahead: 1, small: 50.0, large: 0.0)
    expect(call.under_way.values.map(&:first_day)).to eq([Date.new(2025, 3, 1)] * 2)
  end

  it "gives the January under way apart, up to the last close that both indexes have", :aggregate_failures do
    seed(small, [100.0, 110.0, *([110.0] * 11)])
    seed(large, [100.0, 104.0, *([104.0] * 11)])
    seed_asset_values(small, [Date.new(2025, 1, 9), Date.new(2025, 1, 10)]) { |_date, i| { close: [121.0, 220.0][i] } }
    seed_asset_values(large, [Date.new(2025, 1, 9)]) { { close: 106.08 } }

    expect(call.last_date).to eq(Date.new(2025, 1, 9))
    expect(call.under_way.transform_values { |month| month.change.round(1) }).to eq("^RUT" => 10.0, "^GSPC" => 2.0)
    expect(call.under_way.values).to all(have_attributes(first_day: Date.new(2025, 1, 1), as_of: Date.new(2025, 1, 9)))
    expect(call.januaries.size).to eq(1)
  end

  it "opens January for the first of the two to have a close in it", :aggregate_failures do
    seed(small, [100.0, 110.0, *([110.0] * 11)])
    seed(large, [100.0, 104.0, *([104.0] * 11)])
    seed_asset_values(small, [Date.new(2025, 1, 2)]) { { close: 121.0 } }

    expect(call.last_date).to eq(Date.new(2024, 12, 31))
    expect(call.under_way.transform_values(&:first_day)).to eq("^RUT" => Date.new(2025, 1, 1), "^GSPC" => Date.new(2024, 12, 1))
  end

  it "still follows January if only one index has reached February", :aggregate_failures do
    seed(small, [100.0, 110.0, *([110.0] * 11), 121.0], tail: Date.new(2025, 2, 3))
    seed(large, [100.0, 104.0, *([104.0] * 11), 106.08])

    expect(call.last_date).to eq(Date.new(2025, 1, 31))
    expect(call.under_way.transform_values { |month| month.change.round(1) }).to eq("^RUT" => 10.0, "^GSPC" => 2.0)
    expect(call.januaries.size).to eq(2)
  end

  it "takes the gap from the rounded changes, as a reader does" do
    seed(small, [100.0, 105.13, 105.0])
    seed(large, [100.0, 103.46, 103.0])

    expect(call.januaries.first.gap).to eq(1.6)
  end

  it "lists the months from January on, wherever the history starts", :aggregate_failures do
    flat = [100.0] * 6
    [small, large].each { |asset| seed(asset, flat, start: Date.new(2023, 9, 1)) }

    expect(call.averages.keys).to eq([1, 2, 10, 11, 12])
    expect(call.last_month).to eq(Date.new(2024, 2, 1))
  end

  it "doesn't count a gap that rounds to zero as a win" do
    seed(small, [100.0, 104.04, 104.0])
    seed(large, [100.0, 104.0, 104.0])

    expect(call.averages[1]).to have_attributes(ahead: 0, total: 1)
  end

  it "waits for both indexes and for a first January", :aggregate_failures do
    seed(small, [100.0, 110.0, 110.0])
    expect(call).to be_nil

    seed_asset_values(large, [Date.new(2024, 1, 31), Date.new(2024, 2, 29)]) { { close: 100.0 } }
    expect(call).to be_nil
  end
end
