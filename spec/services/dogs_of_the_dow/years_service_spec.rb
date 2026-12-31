# frozen_string_literal: true

require "rails_helper"

RSpec.describe DogsOfTheDow::YearsService do
  include ActiveSupport::Testing::TimeHelpers

  subject(:years) { described_class.call(session: Assets::GroupSession.new(%w[A B C E DIA])).index_by(&:year) }

  # D leaves the Dow during 2026 and E takes its place. At the close of Dec 30, B and A have the highest yields of 2027;
  # at the close of Dec 31, C and A.
  before do
    stub_dogs_lists({ 2026 => { members: %w[A B C D], yields: { "A" => 4.1, "D" => 3.2 } },
                      2027 => { members: %w[A B C E], dividends: { "A" => 4, "B" => 3, "C" => 2, "E" => 0 } } }, size: 2)
  end

  def seed(through:, after: {})
    closes = { "A" => [80, 100, 100], "B" => [50, 50, 80], "C" => [100, 100, 40], "D" => [10, 15, 15], "E" => [100, 100, 100],
               "DIA" => [400, 440, 440] }
    closes.each do |symbol, (start, dec30, dec31)|
      bars = { "2025-12-31" => start, "2026-12-30" => dec30, "2026-12-31" => dec31 }.select { |day, _| day <= through }
      seed_dog(symbol, bars.merge(after.fetch(symbol, {})), factory: symbol == "DIA" ? :etf : :stock)
    end
  end

  context "with the last close of 2026 still to come, on December 31" do
    before do
      travel_to(Time.utc(2026, 12, 31, 18))
      seed(through: "2026-12-30")
    end

    it "follows the year under way to the close of the day before", :aggregate_failures do
      expect(years[2026]).to have_attributes(as_of: Date.new(2026, 12, 30), finished: false, begun?: true, provisional: false)
      expect(years[2026].dogs.map { [it.symbol, it.yield, it.change.round(1)] }).to eq([["A", 4.1, 25.0], ["D", 3.2, 50.0]])
      expect(years[2026].average.round(1)).to eq(37.5)
      expect(years[2026].fund.round(1)).to eq(10.0)
    end

    it "ranks the next ten at that close, and calls the list provisional", :aggregate_failures do
      expect(years[2027]).to have_attributes(provisional: true, ranked_on: Date.new(2026, 12, 30), begun?: false, average: nil)
      expect(years[2027].dogs.map { [it.symbol, it.yield.round(2)] }).to eq([["B", 6.0], ["A", 4.0]])
    end
  end

  it "keeps the list provisional on the holiday while the close of December 31 is missing" do
    travel_to(Time.utc(2027, 1, 1, 12))
    seed(through: "2026-12-30")

    expect(years[2027]).to have_attributes(provisional: true, ranked_on: Date.new(2026, 12, 30))
  end

  context "with the last close of 2026 stored, on the holiday" do
    before do
      travel_to(Time.utc(2027, 1, 1, 12))
      seed(through: "2026-12-31")
    end

    it "finishes 2026", :aggregate_failures do
      expect(years[2026]).to have_attributes(as_of: Date.new(2026, 12, 31), finished: true)
      expect(years[2026].dogs.map { it.change.round(1) }).to eq([25.0, 50.0])
    end

    it "sets the ten of 2027 at that close, before their first session", :aggregate_failures do
      expect(years[2027]).to have_attributes(provisional: false, ranked_on: Date.new(2026, 12, 31), begun?: false)
      expect(years[2027].dogs.map { [it.symbol, it.yield.round(2), it.change] }).to eq([["C", 5.0, nil], ["A", 4.0, nil]])
    end
  end

  context "after the first session of 2027" do
    before { travel_to(Time.utc(2027, 1, 5, 12)) }

    it "follows the new ten from the last close of 2026", :aggregate_failures do
      seed(through: "2026-12-31", after: { "A" => { "2027-01-04" => 110 }, "B" => { "2027-01-04" => 80 },
                                           "C" => { "2027-01-04" => 50 }, "E" => { "2027-01-04" => 100 },
                                           "DIA" => { "2027-01-04" => 462 } })

      expect(years[2027]).to have_attributes(as_of: Date.new(2027, 1, 4), begun?: true, finished: false)
      expect(years[2027].dogs.map { [it.symbol, it.change.round(1)] }).to eq([["C", 25.0], ["A", 10.0]])
      expect([years[2027].average, years[2027].fund].map { it.round(1) }).to eq([17.5, 5.0])
    end

    it "ranks at the prices of December 31 once later dividends and splits have rescaled its closes" do
      # C paid 0.5 and A split in two in January: the source lowers every close before.
      seed(through: "2026-12-30",
           after: { "A" => { "2026-12-31" => 50, "2027-01-04" => { close: 55, stock_splits: 2 } },
                    "B" => { "2026-12-31" => 80, "2027-01-04" => 80 },
                    "C" => { "2026-12-31" => 39.5, "2027-01-04" => { close: 49.5, dividends: 0.5 } },
                    "E" => { "2026-12-31" => 100, "2027-01-04" => 100 }, "DIA" => { "2026-12-31" => 440, "2027-01-04" => 462 } })

      expect(years[2027].dogs.map { [it.symbol, it.yield.round(2)] }).to eq([["C", 5.0], ["A", 4.0]])
    end
  end

  it "has no year before the first prices" do
    expect(years).to be_empty
  end

  it "leaves out the lists of years further ahead than the next one" do
    stub_dogs_lists({ 2026 => { members: %w[A B C D], yields: { "A" => 4.1, "D" => 3.2 } },
                      2028 => { members: %w[A B C E], yields: { "B" => 5.0, "C" => 4.0 } } }, size: 2)
    travel_to(Time.utc(2026, 12, 31, 18))
    seed(through: "2026-12-30")

    expect(years.keys).to eq([2026])
  end

  it "has no average while one of the ten has no close" do
    travel_to(Time.utc(2027, 1, 1, 12))
    seed(through: "2026-12-31")
    Asset.find_by(symbol: "D").asset_values.where(date: Date.new(2026, 12, 24)..).delete_all

    expect(years[2026]).to have_attributes(average: nil, compared?: false, ahead?: false)
  end

  it "compares no year without the fund's closes" do
    travel_to(Time.utc(2027, 1, 1, 12))
    seed(through: "2026-12-31")
    Asset.find_by(symbol: "DIA").asset_values.where(date: Date.new(2026, 12, 24)..).delete_all

    expect(years[2026]).to have_attributes(fund: nil, compared?: false, ahead?: false)
  end

  it "ranks no list while a member that pays has no close" do
    travel_to(Time.utc(2027, 1, 1, 12))
    seed(through: "2026-12-31")
    Asset.find_by(symbol: "B").asset_values.where(date: Date.new(2026, 12, 24)..).delete_all

    expect(years).not_to have_key(2027)
  end

  it "takes a company that is no longer quoted from its closes and dividends written by hand" do
    stub_dogs_lists({ 2026 => { members: %w[A W], yields: { "W" => 5.0 } } }, size: 1,
                                                                              unlisted: { "W" => DogsOfTheDowLists::Unlisted.new(symbol: "W", name: "W Inc.", closes: { 2025 => 10, 2026 => 12 },
                                                                                                                                 dividends: { 2026 => 1 }) })
    travel_to(Time.utc(2027, 1, 1, 12))
    seed(through: "2026-12-31")

    expect(years[2026].dogs.first.change.round(1)).to eq(30.0)
  end

  it "says what share of tens drawn at random from the year's members the ten did better than" do
    stub_dogs_lists({ 2026 => { members: %w[A C D], yields: { "D" => 3.2 } } }, size: 1)
    travel_to(Time.utc(2027, 1, 1, 12))
    seed(through: "2026-12-31")

    # D made 50%: more than A and C, and as much as itself.
    expect(years[2026].beaten_share).to be_within(5).of(66.7)
  end
end
