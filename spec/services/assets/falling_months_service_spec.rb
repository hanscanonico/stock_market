# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::FallingMonthsService do
  let(:since) { Date.new(2020, 1, 1) }

  def result = described_class.call(symbol: "SPY", others: %w[GLD TLT], since: since, years: [1])

  # One close at the end of each month from December 2019 on, then one on each +later+ date.
  def seed(symbol, *closes, later: [])
    bars = closes.each_with_index.to_h { |close, i| [(Date.new(2019, 12, 1) >> i).end_of_month, close] }
    later.each { |date| bars[date] = closes.last }
    seed_asset_values(create(:etf, symbol: symbol), bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  end

  def path(*changes) = changes.reduce([100.0]) { |closes, change| closes << (closes.last * (1 + (change / 100.0))) }

  it "lists the months that lost 5% or more, with what the others did", :aggregate_failures do
    seed("SPY", *path(-5, 3, -4.9, -10), later: [Date.new(2020, 5, 4)])
    seed("GLD", *path(2, 1, 1, -3))

    expect(result.falls.map(&:month)).to eq([Date.new(2020, 1, 1), Date.new(2020, 4, 1)])
    expect(result.falls.map { |fall| fall.changes["GLD"].round(2) }).to eq([2, -3])
    expect(result.falls.first.changes["TLT"]).to be_nil
  end

  it "measures how closely each one follows, over whole years only", :aggregate_failures do
    changes = [1, -2, 3, 4, -6, 2, 1, 5, -3, 2, 0, 1]
    seed("SPY", *path(*changes), later: [Date.new(2021, 1, 4)])
    seed("GLD", *path(*changes.map { |change| change * 2 }))
    seed("TLT", *path(*changes.map(&:-@)))

    expect(result.correlations["GLD"][1]).to be_within(0.0001).of(1)
    expect(result.correlations["TLT"][1]).to be_within(0.0001).of(-1)
  end

  it "gives no correlation for prices that stopped, or began too late", :aggregate_failures do
    seed("SPY", *path(*([1, -2] * 6)), later: [Date.new(2021, 1, 4)])
    seed("GLD", *path(*([1, -2] * 5)))

    expect(result.last_month).to eq(Date.new(2020, 12, 1))
    expect(result.correlations).to eq("GLD" => { 1 => nil }, "TLT" => { 1 => nil })
  end

  it "leaves out the month still open" do
    seed("SPY", *path(-5, -5), later: [Date.new(2020, 3, 31)])

    expect(result.last_month).to eq(Date.new(2020, 2, 1))
  end

  it "leaves out a month whose last prices are missing" do
    seed("SPY", *path(-5, -5), later: [Date.new(2020, 3, 10), Date.new(2020, 4, 2)])

    expect(result.last_month).to eq(Date.new(2020, 2, 1))
  end

  it "counts a month only once the asset itself has a later price, as a late import may hide its last day" do
    seed("SPY", *path(-5, -5))
    seed("GLD", *path(1, 1), later: [Date.new(2020, 3, 2)])

    expect(result.last_month).to eq(Date.new(2020, 1, 1))
  end

  it "has no result without the asset itself" do
    seed("GLD", *path(1, 1), later: [Date.new(2020, 3, 1)])

    expect(result).to be_nil
  end
end
