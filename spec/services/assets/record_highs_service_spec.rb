# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::RecordHighsService do
  let(:asset) { create(:index, symbol: "^TEST") }

  def closes(bars) = seed_asset_values(asset, bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  def result = described_class.call(symbol: "^TEST")
  def monthly(from, *values) = values.each_with_index.to_h { |close, i| [from >> i, close] }
  def first_year(*later) = monthly(Date.new(2001, 1, 2), 90.0, 100.0, *([95.0] * 10), *later)

  it "counts the closes above every earlier one, once a year of prices has set the level to beat", :aggregate_failures do
    closes(first_year(99.0, 100.0, 101.0, 100.5, 103.0, 102.0))

    expect([result.counted_from, result.total, result.sessions]).to eq([Date.new(2002, 1, 2), 2, 6])
    expect([result.record_on, result.record_close]).to eq([Date.new(2002, 5, 2), 103.0])
    expect(result.last_date).to eq(Date.new(2002, 6, 2))
  end

  it "counts from a January, not from the last days of a year" do
    closes(monthly(Date.new(2000, 12, 29), *([90.0] * 12), 100.0, 101.0))

    expect([result.counted_from, result.by_year]).to eq([Date.new(2002, 1, 29), { 2002 => 1 }])
  end

  it "counts from the January after nine months of prices" do
    closes(monthly(Date.new(2001, 3, 30), *([90.0] * 10), 100.0))

    expect([result.counted_from, result.total]).to eq([Date.new(2002, 1, 30), 1])
  end

  it "counts records by year and finds the longest wait between two of them", :aggregate_failures do
    closes(first_year(101.0, 102.0, *([80.0] * 9), 103.0, 104.0, 105.0))

    expect(result.by_year).to eq(2002 => 3, 2003 => 2)
    expect(result.longest_wait).to eq([Date.new(2002, 2, 2), Date.new(2002, 12, 2)])
    expect(result.record_dates).to eq([Date.new(2002, 1, 2), Date.new(2002, 2, 2), Date.new(2002, 12, 2),
                                       Date.new(2003, 1, 2), Date.new(2003, 2, 2)])
  end

  it "compares what followed a record with what followed any day", :aggregate_failures do
    closes(first_year(110.0, 100.0, 100.0, 100.0, 100.0, 100.0, 99.0, 120.0, 90.0))
    horizon = result.horizons[6]

    expect(horizon.after_record.to_h).to match(total: 1, rise_share: 0.0, average: be_within(0.01).of(-10))
    expect(horizon.after_any_day.to_h).to match(total: 3, rise_share: be_within(0.01).of(100 / 3.0), average: be_within(0.01).of(0))
  end

  it "leaves out the records whose window the prices do not reach, whatever today's date" do
    closes(first_year(110.0, 100.0))

    expect(result.horizons[12].after_record.to_h).to eq(total: 0, rise_share: nil, average: nil)
  end

  it "starts again after a hole in the history" do
    closes(first_year(110.0).merge(monthly(Date.new(2004, 1, 2), *([50.0] * 12), 60.0)))

    expect([result.total, result.record_close]).to eq([1, 60.0])
  end

  it "has no result without an asset, without a year of prices or without a record", :aggregate_failures do
    expect(result).to be_nil
    closes(monthly(Date.new(2001, 1, 2), 100.0, 110.0))
    expect(result).to be_nil
    closes(monthly(Date.new(2001, 3, 2), *([90.0] * 14)))
    expect(result).to be_nil
  end
end
