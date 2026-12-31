# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::BearMarketsService do
  let(:asset) { create(:index, symbol: "^TEST") }

  def closes(bars) = seed_asset_values(asset, bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  def result(since: Date.new(2000)) = described_class.call(symbol: "^TEST", since: since)
  def monthly(from, *values) = values.each_with_index.to_h { |close, i| [from >> i, close] }

  it "starts at 20% below the last high and ends 20% above the low", :aggregate_failures do
    closes(monthly(Date.new(2001, 1, 2), 100.0, 81.0, 80.0, 60.0, 71.0, 72.0, 90.0, 73.0, 72.0, 80.0))
    first, second = result.bear_markets

    expect([first.entered_on, first.low_on, first.depth.round, first.over]).to eq([Date.new(2001, 3, 2), Date.new(2001, 4, 2), -40, true])
    expect([second.entered_on, second.low_on, second.depth.round, second.over]).to eq([Date.new(2001, 9, 2), Date.new(2001, 9, 2), -20, false])
    expect([first.high_on, second.high_on]).to eq([Date.new(2001, 1, 2), Date.new(2001, 7, 2)])
    expect(result).to have_attributes(high: have_attributes(date: Date.new(2001, 7, 2), close: 90), last_close: 80, last_fall: second)
  end

  it "measures each month from the high of the count it is in, which starts again once a fall is over" do
    closes(monthly(Date.new(2001, 1, 2), 100.0, 81.0, 80.0, 60.0, 71.0, 72.0, 90.0, 73.0, 72.0, 81.0))

    expect(result.lowest_months.map { |date, change| [date.month, change.round] })
      .to eq([[1, 0], [2, -19], [3, -20], [4, -40], [5, -29], [6, 0], [7, 0], [8, -19], [9, -20], [10, -10]])
  end

  it "counts in whole cents, as the source's closes are a little off", :aggregate_failures do
    closes(monthly(Date.new(2001, 1, 2), 1000.0998, 800.0802))
    expect(result.bear_markets.sole).to have_attributes(entered_on: Date.new(2001, 2, 2), over: false)

    closes(Date.new(2001, 3, 2) => 960.0999)
    expect(result.bear_markets.sole.over).to be(true)
  end

  it "compares what followed with what follows any day", :aggregate_failures do
    closes(monthly(Date.new(2001, 1, 2), 100.0, 80.0, 90.0, 96.0, 97.0, 98.0, 99.0, 88.0, 100.0))
    horizon = result.horizons[6]

    expect(result.bear_markets.sole.changes[6]).to be_within(0.01).of(10)
    expect([horizon.rises, horizon.total]).to eq([1, 1])
    expect(horizon.usual_rise_share).to be_within(0.01).of(200 / 3.0)
  end

  it "leaves out the windows that the prices do not reach, whatever today's date", :aggregate_failures do
    closes(monthly(Date.new(2001, 1, 2), 100.0, 80.0, 70.0, 75.0))

    expect(result.bear_markets.sole.changes).to eq(6 => nil, 12 => nil, 36 => nil)
    expect(result.last_date).to eq(Date.new(2001, 4, 2))
    expect(result.horizons[12].to_h).to eq(rises: 0, total: 0, usual_rise_share: nil)
  end

  it "starts from the date asked for, after any hole in the history" do
    closes(monthly(Date.new(2001, 1, 2), 100.0, 70.0).merge(monthly(Date.new(2003, 1, 2), 50.0, 60.0, 45.0)))

    expect(result.bear_markets.map(&:entered_on)).to eq([Date.new(2003, 3, 2)])
  end

  it "has no result without an asset or without a fall of 20%", :aggregate_failures do
    expect(result).to be_nil
    closes(monthly(Date.new(2001, 1, 2), 100.0, 81.0))
    expect(result).to be_nil
  end
end
