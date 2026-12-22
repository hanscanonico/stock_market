# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::MonthlyPlansService do
  subject(:result) { described_class.call(symbol: "^SP500TR") }

  let(:index) { create(:index, symbol: "^SP500TR") }

  # Every month opens at 100 and ends at 100, but for the closes given by date.
  def seed(from, to, closes = {})
    months = (from..to).map(&:beginning_of_month).uniq
    dates = months.flat_map { |month| [month, month.end_of_month] }.grep(from..to)
    seed_asset_values(index, dates) { |date, _i| { close: closes.fetch(date.to_s, 100) } }
  end

  def period(years) = result.periods.find { |period| period.years == years }

  context "with ten years and three months" do
    before do
      seed(Date.new(2010, 1, 1), Date.new(2020, 3, 1),
           "2019-12-31" => 90, "2020-01-31" => 120, "2020-02-29" => 110, "2020-03-01" => 50)
    end

    it "values every finished plan at the close of its last month", :aggregate_failures do
      expect(result.periods.map(&:years)).to eq([10])
      expect(period(10).to_h).to include(total: 3, losing: 1, median: be_within(0.001).of(13_200))
      expect(period(10).paid).to eq(12_000)
      expect(period(10).worst).to have_attributes(from: Date.new(2010, 1), to: Date.new(2019, 12), value: be_within(0.001).of(10_800))
      expect(period(10).best).to have_attributes(from: Date.new(2010, 2), to: Date.new(2020, 1), value: be_within(0.001).of(14_400))
    end

    it "values each start in January at the last close, this month's purchase included", :aggregate_failures do
      expect(result.last_date).to eq(Date.new(2020, 3, 1))
      expect(result.starts.map(&:year)).to eq([*2010..2020])
      expect(result.starts.last).to have_attributes(paid: 300, value: be_within(0.001).of(200), gain: -33)
      expect(result.starts.first).to have_attributes(paid: 12_300, value: be_within(0.001).of(6_200))
    end

    it "leaves out a plan whose last month has no closing price near its end", :aggregate_failures do
      index.asset_values.find_by(date: Date.new(2020, 1, 31)).update!(date: Date.new(2020, 1, 20))

      expect(period(10).total).to eq(2)
      expect(period(10).median).to be_within(0.001).of(12_000)
    end
  end

  it "does not count a plan worth exactly the money paid in as a loss" do
    seed(Date.new(2010, 1, 1), Date.new(2020, 3, 1))

    expect(period(10).to_h).to include(total: 3, losing: 0)
  end

  it "counts a gain too small to show as none" do
    seed(Date.new(2010, 1, 1), Date.new(2020, 3, 1), "2020-03-01" => 100.4)

    expect(result.starts.last.gain).to eq(0)
  end

  { 10 => 2010, 11 => 2011 }.each do |day, year|
    it "starts with January #{year} for a history that begins on January #{day}, 2010" do
      seed_asset_values(index, [Date.new(2010, 1, day)]) { |_date, _i| { close: 100 } }
      seed(Date.new(2010, 2, 1), Date.new(2020, 3, 1))

      expect(result.starts.first.year).to eq(year)
    end
  end

  it "leaves out a first month that had begun before the history" do
    seed(Date.new(2010, 1, 20), Date.new(2020, 3, 1))

    expect([period(10).total, period(10).worst.from]).to eq([2, Date.new(2010, 2)])
  end

  it "starts again after a hole in the history" do
    seed(Date.new(2010, 1, 1), Date.new(2021, 3, 1))
    index.asset_values.where(date: Date.new(2010, 6)..Date.new(2010, 8, 31)).delete_all

    expect([period(10).total, period(10).worst.from]).to eq([7, Date.new(2010, 9)])
  end

  it "has nothing to show without the index or its prices", :aggregate_failures do
    expect(result).to be_nil
    index
    expect(described_class.call(symbol: "^SP500TR")).to be_nil
  end
end
