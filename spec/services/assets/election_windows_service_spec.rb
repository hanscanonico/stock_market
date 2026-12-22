# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ElectionWindowsService do
  let(:asset) { create(:index, symbol: "^TEST") }
  let(:election) do
    FrenchPresidentialElections::Election.new(first_round: Date.new(2022, 4, 10), second_round: Date.new(2022, 4, 24))
  end

  def result(elections = [election]) = described_class.call(symbol: "^TEST", elections: elections)

  # Every weekday closes at 100 until a date in +moves+ sets another close, which then holds.
  def seed(until_date, moves = {}, from: Date.new(2021, 9, 1), without: [])
    close = 100.0
    days = (from..until_date).reject { |date| date.saturday? || date.sunday? }
    bars = days.index_with { |date| close = moves.fetch(date, close) }.except(*without)
    seed_asset_values(asset, bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  end

  it "measures each window from the last close before its round", :aggregate_failures do
    seed(Date.new(2023, 5, 1), { Date.new(2021, 10, 11) => 90.0, Date.new(2022, 4, 8) => 80.0, Date.new(2022, 4, 11) => 88.0,
                                 Date.new(2022, 4, 22) => 60.0, Date.new(2022, 4, 25) => 66.0, Date.new(2022, 5, 23) => 90.0,
                                 Date.new(2022, 10, 24) => 30.0, Date.new(2023, 4, 24) => 120.0 })
    row = result.rows.first

    expect(row).to have_attributes(year: 2022, before: be_within(0.01).of(-20), first_round: be_within(0.01).of(10),
                                   between: be_within(0.01).of(-25), second_round: be_within(0.01).of(10))
    expect(row.after).to match(1 => be_within(0.01).of(10), 6 => be_within(0.01).of(50), 12 => be_within(0.01).of(-50))
  end

  it "skips a public holiday after a round" do
    seed(Date.new(2022, 5, 2), { Date.new(2022, 4, 26) => 105.0 }, without: [Date.new(2022, 4, 25)])

    expect(result.rows.first.second_round).to be_within(0.01).of(5)
  end

  it "fills a row as the vote goes on", :aggregate_failures do
    seed(Date.new(2022, 4, 22))
    expect(result.rows.first).to have_attributes(first_round: 0.0, between: nil, second_round: nil, after: { 1 => nil, 6 => nil, 12 => nil })

    seed_asset_values(asset, [Date.new(2022, 4, 25)]) { |_date, _i| { open: 100, close: 100 } }
    asset.update!(last_synced_at: 1.minute.from_now)
    expect(result.rows.first).to have_attributes(between: 0.0, second_round: 0.0, after: { 1 => nil, 6 => nil, 12 => nil })
  end

  it "follows the index up to the last close before the next election", :aggregate_failures do
    seed(Date.new(2022, 4, 8), { Date.new(2021, 10, 8) => 50.0, Date.new(2022, 1, 3) => 55.0 })

    expect(result.rows).to be_empty
    expect(result.upcoming).to have_attributes(election: election, since: Date.new(2021, 10, 8), change: be_within(0.01).of(10))
  end

  it "announces nothing before those six months have begun" do
    seed(Date.new(2021, 10, 1))

    expect(result.upcoming).to be_nil
  end

  it "compares with the change after any day" do
    seed(Date.new(2021, 11, 1), { Date.new(2021, 9, 15) => 110.0 })

    expect(result.after_any_day[1]).to have_attributes(total: 23, rise_share: be_within(0.1).of(43.5))
  end

  it "leaves out an election older than the prices" do
    seed(Date.new(2023, 5, 1), from: Date.new(2022, 1, 3))

    expect(result.rows).to be_empty
  end

  it "leaves out an election whose six months before hold a hole in the prices" do
    seed(Date.new(2022, 5, 2), without: (Date.new(2021, 11, 1)..Date.new(2022, 1, 31)).to_a)

    expect(result.rows).to be_empty
  end

  it "has no result without an asset or without prices", :aggregate_failures do
    expect(result).to be_nil
    asset
    expect(result).to be_nil
  end
end
