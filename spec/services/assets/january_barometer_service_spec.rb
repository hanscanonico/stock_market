# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::JanuaryBarometerService do
  let(:asset) { create(:index, symbol: "^TEST") }

  def result(since: 2020) = described_class.call(symbol: "^TEST", since: since)
  def weekdays(from, to) = (from..to).reject { |date| date.saturday? || date.sunday? }

  # Every weekday closes at 100 until a date in +moves+ sets another close, which then holds.
  def seed(until_date, moves = {}, without: [])
    close = 100.0
    bars = weekdays(Date.new(2019, 12, 2), until_date).index_with { |date| close = moves.fetch(date, close) }.except(*without)
    seed_asset_values(asset, bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  end

  it "measures the first five sessions, January and the rest of a finished year", :aggregate_failures do
    seed(Date.new(2021, 1, 4), { Date.new(2020, 1, 7) => 104.0, Date.new(2020, 1, 8) => 110.0, Date.new(2020, 3, 2) => 99.0 })
    year = result.years.first

    expect(year.first_sessions).to have_attributes(change: be_within(0.01).of(4), rest: be_within(0.01).of(-4.81))
    expect(year.january).to have_attributes(change: be_within(0.01).of(10), rest: be_within(0.01).of(-10))
    expect(year.total).to be_within(0.01).of(-1)
  end

  it "sums up what followed an up start, a down start and any start", :aggregate_failures do
    seed(Date.new(2022, 1, 3), { Date.new(2020, 1, 8) => 110.0, Date.new(2020, 3, 2) => 121.0,
                                 Date.new(2021, 1, 8) => 60.5, Date.new(2021, 3, 1) => 48.4 })
    january = result.january

    expect(january.up).to have_attributes(total: 1, rise_share: 100.0, average: be_within(0.01).of(10))
    expect(january.down).to have_attributes(total: 1, rise_share: 0.0, average: be_within(0.01).of(-20))
    expect(january.any).to have_attributes(total: 2, rise_share: 50.0, average: be_within(0.01).of(-5))
  end

  it "waits for the fifth session, the end of January and the end of the year", :aggregate_failures do
    seed(Date.new(2021, 1, 6))
    expect(result.years.last).to have_attributes(year: 2021, first_sessions: nil, january: nil, total: nil)

    seed_asset_values(asset, [Date.new(2021, 1, 7), Date.new(2021, 1, 8)])
    asset.update!(last_synced_at: 1.minute.from_now)
    expect(result.years.last).to have_attributes(first_sessions: have_attributes(rest: nil), january: nil)
    expect(result.first_sessions.any.total).to eq(1)
  end

  it "leaves out a sign whose sessions are missing", :aggregate_failures do
    seed(Date.new(2021, 1, 4), without: weekdays(Date.new(2020, 1, 2), Date.new(2020, 1, 6)))

    expect(result.years.first.first_sessions).to be_nil
    expect(result.years.first.january.change).to eq(0)
  end

  it "starts with the first whole year after the last hole in the history" do
    seed(Date.new(2022, 1, 3), without: weekdays(Date.new(2020, 6, 1), Date.new(2020, 9, 1)))

    expect(result.years.map(&:year)).to eq([2021, 2022])
  end

  context "with a last session that the price source lacks" do
    before { stub_const("OfficialYearEnds::CLOSES", "^TEST" => { Date.new(2020, 12, 31) => 125.0 }) }

    it "measures that year and the next January from the official close", :aggregate_failures do
      seed(Date.new(2021, 2, 1), without: [Date.new(2020, 12, 31)])

      expect(result.years.first.total).to be_within(0.01).of(25)
      expect(result.years.last.january.change).to be_within(0.01).of(-20)
    end

    it "adds no close before the first one we have" do
      seed(Date.new(2021, 2, 1), without: weekdays(Date.new(2019, 12, 2), Date.new(2020, 12, 31)))

      expect(result(since: 2021)).to be_nil
    end

    it "adds no close after the newest one we have" do
      seed(Date.new(2020, 12, 10))

      expect(result).to have_attributes(last_date: Date.new(2020, 12, 10), years: [have_attributes(total: nil)])
    end
  end

  it "has no result without an asset or without the close of the year before", :aggregate_failures do
    expect(result).to be_nil
    seed(Date.new(2020, 2, 3))
    expect(result(since: 2021)).to be_nil
  end
end
