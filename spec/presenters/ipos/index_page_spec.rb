# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ipos::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  before { seed_ipo_market }

  it "opens on the featured stock and sets it beside the earlier ones old enough", :aggregate_failures do
    page = described_class.build
    standing = page.standing

    expect(standing.listing.symbol).to eq("SPCX")
    expect([page.called(standing.listing), page.name_of(standing.listing)]).to eq(["SpaceX", "Space Exploration Technologies Corp."])
    expect(page.chart).to be_a(Charts::Ages)
    expect(standing.earlier.map(&:symbol)).to contain_exactly("OLD", "MID")
    expect(standing).to have_attributes(age: 19, change: be_within(1e-6).of(0.19), better: 1,
                                        index_change: be_within(1e-6).of((126 / 107.0) - 1))
    expect(standing.middle).to be_within(1e-6).of((((29 / 10.0) + (8.1 / 10)) / 2) - 1)
  end

  it "sets any young stock beside the earlier ones, and falls back on the featured one for an unknown symbol", :aggregate_failures do
    expect(described_class.build(stock: "ANT").standing.earlier.map(&:symbol)).to contain_exactly("OLD", "MID", "SPCX")
    expect(described_class.build(stock: "NOPE").chosen.symbol).to eq("SPCX")
    expect(described_class.build.window).to eq(21)
  end

  it "opens on the newest young stock once the featured one is gone, and on none once all are old", :aggregate_failures do
    stub_const("#{described_class}::FEATURED", "GONE")
    expect(described_class.build.chosen.symbol).to eq("ANT")

    travel_to(Date.new(2031, 2, 3))
    expect(described_class.build).to have_attributes(chosen: nil, standing: nil, chart: nil)
  end

  it "says to which date a stock that stopped trading is followed" do
    seed_sessions("ANT", "2026-02-09", [67])
    page = described_class.build

    expect([page.last_date, page.stopped_on(page.rows.find { it.symbol == "OLD" }), page.stopped_on(page.rows.first)])
      .to eq([Date.new(2026, 2, 9), Date.new(2026, 2, 6), nil])
  end

  it "counts a stock in a period only once it is old enough" do
    horizon = described_class.build.horizons.sole

    expect(horizon).to have_attributes(sessions: 21, count: 2, higher: 50.0, ahead: 50.0,
                                       middle: be_within(1e-6).of(((3.1 + 0.79) / 2) - 1))
  end

  it "sorts the list by a column, the stocks too young for it last", :aggregate_failures do
    expect(described_class.build.rows.map(&:symbol)).to eq(%w[ANT SPCX MID OLD])
    expect(described_class.build(sort: "since").rows.map(&:symbol)).to eq(%w[OLD ANT SPCX MID])
    expect(described_class.build(sort: "name").rows.map(&:symbol)).to eq(%w[ANT MID OLD SPCX])
    expect(described_class.build.returned_count).to eq(1)
    expect(described_class.build(sort: "126").rows.map(&:symbol)).to eq(%w[OLD MID SPCX ANT])
    expect(described_class.build(sort: "zz").sort).to eq("first_day")
  end

  it "places a stock on the page beside the others while young, else in the list, and nowhere outside the list", :aggregate_failures do
    travel_to(Date.new(2031, 1, 20))

    expect(described_class.place_of("ANT")).to eq({ stock: "ANT" })
    expect(described_class.place_of("OLD")).to eq({ anchor: "list" })
    expect(described_class.place_of("SPY")).to be_nil
  end

  it "says why a stock asked for isn't shown", :aggregate_failures do
    seed_ipo_market(also: { "NEWC" => { first_day: "2026-03-02", offer: "20" }, "AGED" => { first_day: "2020-01-02" } })
    create(:stock, symbol: "NEWC", name: "Newco Inc.")

    expect(described_class.build(stock: "NEWC").unshown).to eq(described_class::Unshown.new("Newco Inc. (NEWC)", :not_ready))
    expect(described_class.build(stock: "AGED").unshown).to have_attributes(name: nil, reason: :old)
    expect(described_class.build(stock: "ZZZ").unshown).to have_attributes(reason: :unlisted)
    expect([described_class.build(stock: "ANT").unshown, described_class.build.unshown]).to eq([nil, nil])
  end

  it "names the young stocks in the menu by their short name, else by name and ticker" do
    page = described_class.build

    expect(page.followed.map { page.menu_name(it) }).to eq(["Anthropic", "SpaceX", "Mid Co (MID)", "Old Co (OLD)"])
  end
end
