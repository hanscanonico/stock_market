# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::PresidenciesService do
  subject(:result) { described_class.call(symbol: "^GSPC", presidencies: presidencies) }

  let(:index) { create(:index, symbol: "^GSPC") }
  let(:presidencies) do
    [%w[First 2020-01-20 2021-01-20], %w[Second 2021-01-20 2023-02-01], %w[Third 2023-02-01 2025-02-01]].map do |name, *days|
      from, to = days.map { |day| Date.parse(day) }
      Presidencies::Presidency.new(name: name, from: from, to: to)
    end
  end

  # Flat at 100 but for the given days, up to the last of them.
  def seed(first = "2020-01-02", **changes)
    changes = changes.transform_keys { |day| Date.parse(day) }
    dates = (Date.parse(first)..changes.keys.last).select(&:on_weekday?)
    close = 100
    seed_asset_values(index, dates) { |date, _i| { close: close = changes.fetch(date, close) } }
  end

  def figures(attribute) = result.terms.to_h { |term| [term.name, term.public_send(attribute)&.round(1)] }

  context "with a third president 30 days into the job" do
    before do
      seed("2020-01-17" => 80, "2020-01-20" => 100, "2020-06-01" => 60, "2021-01-19" => 120, "2021-01-20" => 90, "2021-02-19" => 132,
           "2021-02-22" => 100, "2023-01-31" => 240, "2023-02-01" => 300, "2023-03-02" => 180, "2023-03-03" => 216)
    end

    it "measures each presidency from the last close before it to the last one before the next" do
      expect(figures(:change)).to eq("First" => 50, "Second" => 100, "Third" => -10)
    end

    it "gives a pace per year from one year on" do
      expect(figures(:yearly)).to eq("First" => 49.5, "Second" => 40.7, "Third" => nil)
    end

    it "measures the deepest fall from the highest close since the start" do
      expect(figures(:fall)).to eq("First" => -40, "Second" => -25, "Third" => -40)
    end

    it "sets the others at the same day of their time in office", :aggregate_failures do
      expect(result).to have_attributes(days: 30, unfinished: result.terms.last)
      expect(figures(:same_day)).to eq("First" => 25, "Second" => 10, "Third" => -10)
    end
  end

  it "has nothing at a day that a shorter presidency never reached" do
    seed("2021-01-19" => 100, "2024-02-02" => 110)

    expect(figures(:same_day)).to eq("First" => nil, "Second" => 0, "Third" => 10)
  end

  it "gives no pace per year under a year in office" do
    seed("2021-01-19" => 100, "2021-12-20" => 110)

    expect(result.unfinished).to have_attributes(name: "Second", yearly: nil)
  end

  it "leaves out a president who took office before the first price" do
    seed("2020-02-03", "2021-01-19" => 100, "2023-01-31" => 110)

    expect(result.terms.map(&:name)).to eq(["Second"])
  end

  it "counts up to the last close of a series that stopped during an earlier presidency" do
    seed("2021-02-01" => 100, "2022-01-20" => 110)

    expect(result).to have_attributes(days: 365, unfinished: have_attributes(name: "Second", change: 10), terms: have_attributes(size: 2))
  end

  it "leaves out the presidencies before a hole in the history" do
    seed("2021-02-01" => 100)
    dates = (Date.new(2022, 12, 1)..Date.new(2023, 3, 1)).select(&:on_weekday?)
    seed_asset_values(index, dates) { |_date, _i| { close: 200 } }

    expect(result.terms.map(&:name)).to eq(["Third"])
  end

  it "counts the day a president takes office in their own term" do
    seed("2023-01-31" => 100, "2023-02-01" => 110)

    expect(result).to have_attributes(days: 0, unfinished: have_attributes(name: "Third", change: 10))
  end

  it "has no unfinished term once the last one is over", :aggregate_failures do
    seed("2023-02-01" => 110, "2025-02-03" => 200)

    expect(result).to have_attributes(unfinished: nil, days: nil, last_date: Date.new(2025, 2, 3))
    expect(result.terms.last).to have_attributes(name: "Third", change: 10, same_day: nil)
  end

  it "has no result without a presidency to measure, or without the asset", :aggregate_failures do
    expect(described_class.call(symbol: "^FCHI", presidencies: presidencies)).to be_nil
    seed("2023-02-01", "2023-03-01" => 110)
    expect(result).to be_nil
  end
end
