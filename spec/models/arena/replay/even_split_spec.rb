# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Replay::EvenSplit do
  let(:agent) { Arena::Agent.new(strategy_key: "momentum_5d", horizon: "week", config: {}) }
  let(:friday) { Date.new(2025, 12, 26) }

  def split_through(ends_on)
    market = Arena::Replay::Market.new(agent: agent, starts_on: friday, ends_on: ends_on)
    described_class.new(market: market, agent: agent).tap do |split|
      market.trading_days.each { |day| split.visit(day) }
    end
  end

  def closes(asset, by_date)
    by_date.each { |date, close| create(:stock_value, asset: asset, date: date, base_price: close) }
  end

  it "holds the same money in every asset and values it once a week and on the last day" do
    closes(create(:stock), friday - 1 => 100, friday => 100, friday + 3 => 120, friday + 4 => 130, friday + 5 => 140)
    closes(create(:stock), friday - 1 => 50, friday => 50, friday + 3 => 50, friday + 4 => 50, friday + 5 => 25)

    expect(split_through(friday + 5).points).to eq(
      [[friday, 100_000.0], [friday + 3, 110_000.0], [friday + 5, 95_000.0]]
    )
  end

  context "with a strategy on a few chosen assets" do
    let(:chosen) { create_list(:stock, 2) }
    let(:agent) { Arena::Agent.new(strategy_key: "custom_rules", horizon: "continuous", config: { "symbols" => chosen.map(&:symbol) }) }

    it "values them every day, and starts each year on its first session" do
      new_year = Date.new(2026, 1, 2) # a Friday, in the same week as the last session of 2025
      closes(chosen.first, friday - 1 => 100, friday => 100, new_year - 2 => 200, new_year => 200, new_year + 3 => 400)
      closes(chosen.last, friday - 1 => 100, friday => 100, new_year - 2 => 100, new_year => 100, new_year + 3 => 100)

      expect(split_through(new_year + 3).points)
        .to eq([[friday, 100_000.0], [new_year - 2, 150_000.0], [new_year, 150_000.0], [new_year + 3, 225_000.0]])
    end
  end

  context "with a rotation that falls back on another asset" do
    let(:listed) { create_list(:stock, 2) }
    let(:refuge) { create(:etf, symbol: "BND") }
    let(:agent) { Arena::Agent.new(strategy_key: "rotation", horizon: "continuous", config: { "symbols" => listed.map(&:symbol), "refuge" => "BND" }) }

    it "leaves that one out, as the rotation doesn't choose it", :aggregate_failures do
      [*listed, refuge].zip([200, 100, 900]) { |asset, close| closes(asset, friday - 1 => 100, friday => 100, friday + 3 => close) }
      split = split_through(friday + 3)

      expect(split.points.last).to eq([friday + 3, 150_000.0])
      expect(split.size).to eq(2)
    end
  end

  it "splits what it has again each year, over the assets listed since" do
    monday = Date.new(2026, 1, 5)
    closes(create(:stock), friday - 1 => 100, friday => 100, monday => 200, monday + 7 => 200)
    closes(create(:stock), friday + 4 => 10, friday + 7 => 10, monday => 10, monday + 7 => 20)

    split = split_through(monday + 7)

    expect(split.points).to eq([[friday, 100_000.0], [friday + 4, 100_000.0], [monday, 200_000.0], [monday + 7, 300_000.0]])
    expect(split.size).to eq(2)
  end

  it "keeps the last price of an asset that stops quoting" do
    closes(create(:stock), friday - 1 => 100, friday => 100)
    closes(create(:stock), friday - 1 => 100, friday => 100, friday + 5 => 300)

    expect(split_through(friday + 5).points.last).to eq([friday + 5, 200_000.0])
  end
end
