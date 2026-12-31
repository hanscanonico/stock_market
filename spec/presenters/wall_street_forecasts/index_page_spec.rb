# frozen_string_literal: true

require "rails_helper"

RSpec.describe WallStreetForecasts::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  subject(:page) { described_class.build }

  let(:source) { WallStreetTargets::Source.new(publisher: "Wire", url: "https://example.com/", published_on: Date.new(2024, 12, 15)) }
  let(:outlook) do
    WallStreetTargets::Outlook.new(year: 2027, targets: [150, 132, 180].map do |level|
      WallStreetTargets::Target.new(bank: "Bank #{level}", level: level, source: source, revision: nil)
    end)
  end
  let(:index) { create(:index, symbol: "^GSPC") }

  def forecast(year, level)
    WallStreetTargets::Forecast.new(year: year, level: level, as_of: nil, count: 20, banks_by: nil, sources: [source], outlook: false)
  end

  # 1949 doubles, then 10% a year to 2024 (close 100 at the end of 2024), 2025 rises 20%.
  def seed_history(closes = {})
    year_ends = (1948..2024).to_h { |year| [Date.new(year, 12, 31), 100 / (1.1**(2024 - year))] }
    year_ends[Date.new(1948, 12, 31)] /= 2
    year_ends[Date.new(2025, 12, 31)] = 120
    all = year_ends.merge(closes)
    seed_asset_values(index, all.keys) { |date, _i| { close: all[date] } }
  end

  before do
    allow(WallStreetTargets).to receive_messages(forecasts: [forecast(2025, 105), forecast(2026, 126), outlook.forecast],
                                                 newest_outlook: outlook)
  end

  describe WallStreetForecasts::IndexPage::Record do
    def record(miss, usual_miss) = described_class.new(years: [Data.define(:miss, :usual_miss).new(miss, usual_miss)])

    it "calls misses within a point, as shown, about the same" do
      expect([record(13.5, 12.6), record(13.551, 12.6), record(13.6, 12.649), record(2.3, 1.3), record(12.6, 13.6)].map(&:comparison))
        .to eq(%i[similar further further further closer])
    end
  end

  context "on December 31, before the year's last close" do
    before do
      travel_to(Date.new(2026, 12, 31))
      seed_history(Date.new(2026, 12, 30) => 132)
    end

    it "sets each forecast beside the year's change and a usual year", :aggregate_failures do
      expect(page.years.map { |year| [year.year, year.ytd] }).to eq([[2026, true], [2025, false]])
      expect(page.years.last).to have_attributes(said: be_within(1e-9).of(5), change: be_within(1e-6).of(20),
                                                 usual: be_within(1e-6).of(10), miss: be_within(1e-6).of(15))
      expect(page.years.last).to be_usual_closer
      expect(page.years.first).to have_attributes(said: be_within(1e-9).of(5), change: be_within(1e-6).of(10))
    end

    it "keeps the year under way out of the record" do
      expect(page.record).to have_attributes(total: 1, miss: be_within(1e-6).of(15), usual_miss: be_within(1e-6).of(10),
                                             comparison: :further, rises_said: 1, rises: 1)
    end

    it "draws what the index did, and what the banks said, in the full years alone" do
      expect(page.chart.values).to match(2025 => [be_within(1e-6).of(20), be_within(1e-9).of(5)])
    end

    it "keeps the column of a year between two forecasts that has none itself" do
      allow(WallStreetTargets).to receive(:forecasts).and_return([forecast(2023, 80), forecast(2025, 105)])

      expect(page.chart.values.transform_values(&:last)).to match(2023 => be_a(Float), 2024 => nil, 2025 => be_a(Float))
      expect(page.chart.values[2024].first).to be_within(1e-3).of(10)
    end

    it "measures next year's targets from the newest close, and says which", :aggregate_failures do
      expect(page.outlook).to have_attributes(year: 2027, start: 132, as_of: Date.new(2026, 12, 30), level: 154)
      expect(page.outlook.said(132)).to eq(0)
      expect(page.outlook.usual).to be_within(1e-6).of(((10 * 75) + 20) / 76.0)
    end

    it "follows the year under way and next year's targets" do
      expect(page.indexes).to contain_exactly(have_attributes(symbol: "^GSPC", year: have_attributes(year: 2026), outlook: page.outlook))
    end
  end

  context "on New Year's Day, with the last close stored" do
    before do
      travel_to(Date.new(2027, 1, 1))
      seed_history(Date.new(2026, 12, 30) => 132, Date.new(2026, 12, 31) => 120)
    end

    it "counts the year that ended" do
      expect(page.record).to have_attributes(total: 2, rises: 1, comparison: :similar)
    end

    it "measures next year's targets from that close, with a usual year that includes it", :aggregate_failures do
      expect(page.outlook).to have_attributes(start: 120, as_of: nil)
      expect(page.outlook.usual).to be_within(1e-6).of(((10 * 75) + 20) / 77.0)
      expect(page.outlook.usual_level).to be_within(1e-6).of(120 * (1 + (page.outlook.usual / 100)))
    end

    it "follows no year before the first session" do
      expect(page.indexes.sole).to have_attributes(year: nil, outlook: page.outlook)
    end
  end

  context "after the first session of the new year" do
    before do
      travel_to(Date.new(2027, 1, 5))
      seed_history(Date.new(2026, 12, 31) => 120, Date.new(2027, 1, 4) => 126)
    end

    it "sets the new year's average beside its start", :aggregate_failures do
      expect(page.current).to have_attributes(year: 2027, said: be_within(1e-9).of(28.333333333), change: be_within(1e-6).of(5))
      expect(page.outlook).to have_attributes(start: 120, as_of: nil)
    end
  end

  context "once the year of the targets is over" do
    before do
      travel_to(Date.new(2028, 1, 3))
      seed_history(Date.new(2026, 12, 31) => 120, Date.new(2027, 12, 31) => 150)
    end

    it "keeps it as a row of the table" do
      expect([page.outlook, page.years.first.year, page.record.total]).to eq([nil, 2027, 3])
    end
  end

  it "calls neither closer in a year under way, or in a tie as shown", :aggregate_failures do
    travel_to(Date.new(2026, 12, 31))
    seed_history(Date.new(2026, 12, 30) => 132)
    allow(WallStreetTargets).to receive(:forecasts).and_return([forecast(2025, 110.04), forecast(2026, 132)])

    expect(page.years.map { |year| [year.year, year.banks_closer?, year.usual_closer?] }).to eq([[2026, false, false], [2025, false, false]])
  end

  it "calls the banks closer in a year they missed by less, and over the years" do
    travel_to(Date.new(2026, 12, 31))
    seed_history
    allow(WallStreetTargets).to receive(:forecasts).and_return([forecast(2025, 118)])

    expect([page.years.sole.banks_closer?, page.record.comparison]).to eq([true, :closer])
  end

  it "follows no targets before the close of the year before them" do
    travel_to(Date.new(2026, 6, 1))
    seed_history

    expect([page.outlook, page.indexes]).to eq([nil, []])
  end

  it "counts a target that the price has reached as passed", :aggregate_failures do
    travel_to(Date.new(2027, 1, 1))
    seed_history(Date.new(2026, 12, 31) => 120)
    live = instance_double(LiveQuotes::InstrumentPrice, price: 150.0)

    expect(page.outlook.passed(live)).to eq(2)
    expect(page.outlook.gap(180, live)).to be_within(1e-9).of(20)
  end

  it "has nothing to set a forecast against without the close where its year began" do
    travel_to(Date.new(2027, 1, 1))
    seed_asset_values(index, [Date.new(2025, 12, 31), Date.new(2026, 12, 31)]) { |_date, i| { close: 100 + i } }

    expect([page.years, page.record, page.chart, page.outlook&.start]).to eq([[], nil, nil, 101])
  end
end
