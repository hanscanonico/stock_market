# frozen_string_literal: true

require "rails_helper"

RSpec.describe NextYears::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Date.new(2026, 12, 22)) }

  # One close at the end of each year from +first+ on, moved by each change in percent.
  def seed(changes, first: 2000, last: nil)
    closes = changes.reduce([100.0]) { |all, change| [*all, all.last * (1 + (change / 100.0))] }
    dates = Array.new(closes.size) { |i| Date.new(first + i, 12, 31) }
    dates[-1] = last if last
    seed_asset_values(create(:index, symbol: "^GSPC"), dates) { |_date, i| { close: closes[i] } }
  end

  def index = described_class.build(locale: :en).indexes.first
  def runs = index.years.to_h { |year| [year.year, year.run] }
  def groups(list) = list.to_h { |group| [group.key, [group.rises, group.total]] }

  it "counts gains and falls in a row, but not a run that may be older than our first year", :aggregate_failures do
    seed([5, 5, -5, -5, 5, 0, 5, 5])

    expect(runs).to eq(2001 => nil, 2002 => nil, 2003 => -1, 2004 => -2, 2005 => 1, 2006 => 0, 2007 => 1, 2008 => 2)
    expect(groups(index.gains)).to eq(1 => [1, 2])
    expect(groups(index.falls)).to eq(-1 => [0, 1], -2 => [1, 1])
  end

  it "groups the longest runs together, after the shorter ones", :aggregate_failures do
    seed([-5, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, 1])

    expect([groups(index.gains), groups(index.falls)])
      .to eq([{ 1 => [1, 1], 2 => [1, 1], 3 => [1, 1], 4 => [1, 1], 5 => [2, 3] }, { -1 => [0, 1], -2 => [0, 1], -3 => [1, 2] }])
    expect(index.runs.map(&:key)).to eq([1, 2, 3, 4, 5, -1, -2, -3])
  end

  it "sorts the years by the size of their change, each limit in the higher group", :aggregate_failures do
    seed([25, 20, 12, 10, 3, 0, -10, -12, 8])

    expect(index.kinds.to_h { |group| [group.key, group.years.map(&:year)] })
      .to eq(strong: [2001, 2002], good: [2003, 2004], small: [2005, 2006], weak: [2007], bad: [2008])
    expect(index.best_to_worst.map(&:year)).to eq([2001, 2002, 2003, 2004, 2009, 2005, 2006, 2007, 2008])
  end

  it "breaks the chain at a missing year", :aggregate_failures do
    seed([-5, 5, 5, 5, 5, 5])
    Assets::Value.find_by(date: Date.new(2003, 12, 31)).destroy

    expect(runs).to eq(2001 => nil, 2002 => 1, 2005 => nil, 2006 => nil)
    expect(index.finished.map(&:year)).to eq([2001, 2005])
  end

  context "with a year under way" do
    it "looks at that year in December and keeps the one before out of the counts", :aggregate_failures do
      seed([-5, 5, 5], first: 2023, last: Date.new(2026, 12, 21))

      expect([index.watched.year, index.watched.run]).to eq([2026, 2])
      expect(index.finished.map(&:year)).to eq([2024])
    end

    [Date.new(2027, 1, 1), Date.new(2027, 1, 2), Date.new(2027, 1, 4)].each do |today|
      it "still looks at that year on #{today}, while its last close is missing", :aggregate_failures do
        travel_to(today)
        seed([-5, 5, 5], first: 2023, last: Date.new(2026, 12, 30))

        expect([index.watched.year, index.current.year]).to eq([2026, 2026])
        expect(index.finished.map(&:year)).to eq([2024])
      end
    end

    it "looks at the last full year until then", :aggregate_failures do
      travel_to(Date.new(2026, 12, 1))
      seed([-5, 5, 5], first: 2023, last: Date.new(2026, 11, 30))

      expect([index.watched.year, index.current.year]).to eq([2025, 2026])
    end

    it "looks at the last full year too once prices stopped in a December now past", :aggregate_failures do
      travel_to(Date.new(2027, 3, 1))
      seed([-5, 5, 5], first: 2023, last: Date.new(2026, 12, 4))

      expect([index.watched.year, index.current.year]).to eq([2025, 2026])
    end
  end

  context "with a single year" do
    it "has no index to show" do
      seed([5])

      expect(described_class.build(locale: :en).indexes).to eq([])
    end
  end
end
