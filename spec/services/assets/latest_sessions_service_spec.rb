# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::LatestSessionsService do
  subject(:result) { described_class.call(symbol: "^GSPC") }

  let(:index) { create(:index, symbol: "^GSPC") }

  # A flat year at 100, then one close per weekday from January 1, 2024.
  def seed(*closes)
    seed_asset_values(index, weekdays(Date.new(2022, 12, 1), Date.new(2023, 12, 29))) { { close: 100 } }
    seed_closes(Date.new(2024, 1, 1), closes)
  end

  def seed_closes(from, closes)
    seed_asset_values(index, weekdays(from, from + 60).first(closes.size)) { |_date, i| { close: closes[i] } }
  end

  def weekdays(from, to) = (from..to).select(&:on_weekday?)
  def last = result.sessions.first

  it "gives the last ten sessions, newest first, with their close and change", :aggregate_failures do
    seed(*101..112)

    expect(result.sessions.map(&:close)).to eq(112.downto(103).to_a)
    expect(last).to have_attributes(date: Date.new(2024, 1, 16), change: be_within(0.001).of(0.901))
    expect(result).to have_attributes(first_date: Date.new(2022, 12, 1), run: 12)
  end

  it "dates a rise by the last one at least as large, and its close by the last one at least as high" do
    seed(110, 99, 98, 97, 96, 95, 104.5)

    # +10% on January 1, then +10% again: an equal day counts.
    expect(last).to have_attributes(move_since: Date.new(2024, 1, 1), close_since: Date.new(2024, 1, 1))
  end

  it "keeps the latest of the earlier sessions that compare" do
    seed(110, 99, 110, 98, 97, 96, 95, 104.5)

    expect(last).to have_attributes(move_since: Date.new(2024, 1, 3), close_since: Date.new(2024, 1, 3))
  end

  it "dates a fall by the last one at least as large, and its close by the last one at least as low" do
    seed(90, 95, 96, 97, 98, 99, 90)

    expect(last).to have_attributes(move_since: Date.new(2024, 1, 1), close_since: Date.new(2024, 1, 1))
  end

  it "gives a date five sessions back" do
    seed(110, 99, 98, 97, 96, 105.6)

    expect(last).to have_attributes(move_since: Date.new(2024, 1, 1), close_since: Date.new(2024, 1, 1))
  end

  it "gives no date less than five sessions back" do
    seed(100, 110, 99, 98, 97, 106.7)

    expect(last).to have_attributes(move_since: nil, close_since: nil)
  end

  it "says that nothing compares with a record rise", :aggregate_failures do
    seed(101, 120)

    expect(last).to have_attributes(move_since: :ever, close_since: :ever)
    expect(result).to have_attributes(record_on: Date.new(2024, 1, 2), record_close: 120)
  end

  it "compares an unchanged close with nothing, and dates a record from the first of equal closes", :aggregate_failures do
    seed(120, 120, 119, 118, 117, 116, 115, 115)

    expect(last).to have_attributes(change: 0, move_since: nil, close_since: nil)
    expect(result).to have_attributes(run: 1, record_on: Date.new(2024, 1, 1))
  end

  it "looks no further back than the date it is given" do
    seed(90, 91, 92, 93, 94, 95, 85.5)
    result = described_class.call(symbol: "^GSPC", from: Date.new(2022, 12, 5))

    expect(result.first_date).to eq(Date.new(2022, 12, 5))
  end

  it "has nothing to compare with in under a year of prices" do
    seed_asset_values(index, weekdays(Date.new(2023, 1, 9), Date.new(2024, 1, 5)))

    expect(result).to be_nil
  end

  it "has nothing to compare with in under a year since a hole in the prices" do
    seed(100, 101)
    seed_closes(Date.new(2024, 6, 3), [102, 103])
    expect(result).to be_nil
  end
end
