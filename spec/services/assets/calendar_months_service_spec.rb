# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::CalendarMonthsService do
  let(:asset) { create(:index, symbol: "^TEST") }

  def closes(bars) = seed_asset_values(asset, bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  def result = described_class.call(symbol: "^TEST")
  def month_ends(from, *values) = values.each_with_index.to_h { |close, i| [(from >> i).end_of_month, close] }

  it "sums up each month of the calendar, over all years and the last twenty", :aggregate_failures do
    # Every January loses 10% for the first two years, then gains 10%; every other month is flat.
    path = (1..22).reduce([100.0]) { |bars, year| bars + ([bars.last * (year < 3 ? 0.9 : 1.1)] * 12) }
    closes(month_ends(Date.new(2000, 12, 1), *path))
    january = result.months[1]

    expect(january.all_years.to_h).to match(total: 22, rise_share: be_within(0.01).of(90.91), average: be_within(0.01).of(8.18))
    expect(january.recent_years.to_h).to match(total: 20, rise_share: 100.0, average: be_within(0.01).of(10))
    expect(result.months[2].all_years).to have_attributes(rise_share: 0.0, average: 0.0)
  end

  it "measures each half of the year from the close before it", :aggregate_failures do
    closes(month_ends(Date.new(2020, 10, 1), 100.0, 1.0, 1.0, 1.0, 1.0, 1.0, 120.0, 1.0, 1.0, 1.0, 1.0, 1.0, 90.0, 1.0))

    expect(result.halves[:november_to_april].all_years).to have_attributes(total: 1, average: be_within(0.01).of(20))
    expect(result.halves[:may_to_october].all_years).to have_attributes(total: 1, average: be_within(0.01).of(-25))
  end

  it "leaves out the month still under way, and one whose last sessions are missing", :aggregate_failures do
    bars = month_ends(Date.new(2020, 1, 1), *([100.0] * 14)).merge(Date.new(2021, 3, 30) => 100.0)
    bars.delete(Date.new(2020, 6, 30))
    closes(bars.merge(Date.new(2020, 6, 20) => 100.0, Date.new(2020, 7, 15) => 100.0))

    expect([result.first_month, result.last_month]).to eq([Date.new(2020, 2, 1), Date.new(2021, 2, 1)])
    expect([6, 7, 3].map { |month| result.months[month].all_years.total }).to eq([0, 0, 1])
  end

  it "takes a last session up to four days before the end of its month", :aggregate_failures do
    bars = month_ends(Date.new(2020, 1, 1), *([100.0] * 15)).except(Date.new(2020, 4, 30)).merge(Date.new(2020, 5, 15) => 100.0)

    [[26, 1], [25, 0]].each do |day, total|
      asset.asset_values.delete_all
      closes(bars.merge(Date.new(2020, 4, day) => 100.0))
      expect(result.months[4].all_years.total).to eq(total)
    end
  end

  it "takes the official close of a last session that the price source lacks" do
    stub_const("OfficialYearEnds::CLOSES", "^TEST" => { Date.new(2020, 12, 31) => 125.0 })
    closes(month_ends(Date.new(2019, 12, 1), *([100.0] * 15)).except(Date.new(2020, 12, 31)).merge(Date.new(2020, 12, 30) => 100.0))

    expect([12, 1].map { |month| result.months[month].all_years.average.round(1) }).to eq([25.0, -10.0])
  end

  it "starts after the last hole in the history" do
    closes(month_ends(Date.new(2010, 1, 1), *([50.0] * 14)).merge(month_ends(Date.new(2020, 1, 1), *([100.0] * 15))))

    expect(result.first_month).to eq(Date.new(2020, 2, 1))
  end

  it "has no result without an asset or without a year of finished months", :aggregate_failures do
    expect(result).to be_nil
    closes(month_ends(Date.new(2020, 1, 1), *([100.0] * 12)))
    expect(result).to be_nil
  end

  describe "the turn of the year" do
    let(:year) { month_ends(Date.new(2019, 11, 1), *([100.0] * 13)) }

    def turn(december, january, start: 2020)
      december.to_h { |day, close| [Date.new(start, 12, day), close] }
              .merge(january.to_h { |day, close| [Date.new(start + 1, 1, day), close] })
    end

    it "runs from the close before the last five sessions of December to the second of January" do
      december = { 22 => 90.0, 23 => 100.0, 24 => 1.0, 28 => 1.0, 29 => 1.0, 30 => 1.0, 31 => 1.0 }
      closes(year.merge(turn(december, { 4 => 1.0, 5 => 104.0, 6 => 1.0 })))

      expect(result.rallies).to match(2020 => be_within(0.01).of(4))
    end

    it "keeps the last ten winters only" do
      sessions = [23, 24, 28, 29, 30, 31].index_with(100.0)
      turns = (2005..2016).map { |start| turn(sessions, { 4 => 100.0, 5 => 101.0 }, start: start) }
      closes(month_ends(Date.new(2005, 11, 1), *([100.0] * 140)).merge(*turns))

      expect(result.rallies.keys).to eq((2007..2016).to_a)
    end

    it "waits for the second session of January" do
      closes(year.merge(turn({ 23 => 100.0, 24 => 1.0, 28 => 1.0, 29 => 1.0, 30 => 1.0, 31 => 1.0 }, { 4 => 1.0 })))

      expect(result.rallies).to be_empty
    end

    it "skips a window too long to be complete" do
      december = { 18 => 100.0, 21 => 1.0, 22 => 1.0, 23 => 1.0, 24 => 1.0, 28 => 1.0 }
      closes(year.merge(turn(december, { 4 => 1.0, 5 => 104.0 })))

      expect(result.rallies).to be_empty
    end
  end
end
