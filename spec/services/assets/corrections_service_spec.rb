# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::CorrectionsService do
  let(:asset) { create(:index, symbol: "^TEST") }

  def seed(from, *values)
    closes = values.each_with_index.to_h { |close, i| [from >> i, close] }
    seed_asset_values(asset, closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def result(since: Date.new(2000)) = described_class.call(symbol: "^TEST", since: since)
  def month(number, year = 2001) = Date.new(year, number, 2)

  it "follows a fall from its high to its lowest close and back", :aggregate_failures do
    seed(month(1), 90, 100, 91, 90, 85, 99, 100, 101)
    fall = result.corrections.sole

    expect(fall).to have_attributes(high_on: month(2), entered_on: month(4), low_on: month(5), over: true, back_on: month(7))
    expect(fall.depth).to be_within(0.001).of(-15)
    expect(fall.days_to_high).to eq(150)
  end

  it "ends a fall 20% above its lowest close, and starts again from the next high", :aggregate_failures do
    seed(month(1), 100, 50, 59, 60, 54, 55, 60)
    first, second = result.corrections

    expect(first).to have_attributes(entered_on: month(2), over: true, back_on: nil, days_to_high: nil)
    expect(second).to have_attributes(high_on: month(4), entered_on: month(5), over: true, back_on: month(7))
  end

  it "measures each month from the high of the count it is in" do
    seed(month(1), 100, 50, 59, 60, 54, 55, 60)

    expect(result.lowest_months.map { |date, change| [date, change.round] })
      .to eq([[month(1), 0], [month(2), -50], [month(3), -41], [month(4), 0], [month(5), -10], [month(6), -8], [month(7), 0]])
  end

  it "gives the lowest day of each of two falls in one month" do
    seed_asset_values(asset, (2..5).map { |day| Date.new(2020, 3, day) }) { |_date, i| { close: [100, 80, 100, 85][i] } }

    expect(result.lowest_months).to eq([[Date.new(2020, 3, 3), -20.0], [Date.new(2020, 3, 5), -15.0]])
  end

  it "counts a rebound and a new low in the same fall" do
    seed(month(1), 100, 90, 96, 80, 96)

    expect(result.corrections.sole).to have_attributes(high_on: month(1), low_on: month(4), over: true)
  end

  it "keeps a fall under way, with the last close against its high", :aggregate_failures do
    seed(month(1), 100, 80, 94)

    expect(result.corrections.sole).to have_attributes(over: false, back_on: nil, year_after: nil)
    expect(result).to have_attributes(high: have_attributes(date: month(1), close: 100), last_close: 94)
  end

  it "sets the last close against the highest one since the last fall", :aggregate_failures do
    seed(month(1), 100, 50, 60, 80, 76)

    expect(result.corrections.sole.over).to be(true)
    expect(result).to have_attributes(high: have_attributes(date: month(4), close: 80), last_close: 76)
  end

  it "forgets the highs before the last fall", :aggregate_failures do
    seed(month(1), 100, 80, 120, 90, 110, 104.5)

    expect(result.corrections.size).to eq(2)
    expect(result.high.close).to eq(110)
  end

  it "compares the year after the first close 10% down with the year after any day", :aggregate_failures do
    seed(month(1), *([100, 90] + ([95] * 10)), 99, 81)

    expect(result.corrections.sole.year_after).to be_within(0.001).of(-10)
    expect(result.usual_rise_share).to eq(0)
    expect(result.last_date).to eq(month(2, 2002))
  end

  it "starts from the date asked for" do
    seed(month(1), 200, 100, 95, 85)

    expect(result(since: month(2)).corrections.sole).to have_attributes(high_on: month(2), entered_on: month(4))
  end

  it "has no result without an asset or a fall of 10%", :aggregate_failures do
    expect(result).to be_nil
    seed(month(1), 100, 91)
    expect(result).to be_nil
  end
end
