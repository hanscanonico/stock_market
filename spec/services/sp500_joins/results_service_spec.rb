# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sp500Joins::ResultsService do
  include ActiveSupport::Testing::TimeHelpers

  subject(:result) { described_class.call }

  before do
    travel_to(Time.utc(2026, 3, 2, 22))
    seed_sp500_joins
  end

  let(:new_co) { result.additions.find { it.symbol == "NEW" } }

  it "starts each company at the last close before it joined, with the index over the same sessions", :aggregate_failures do
    expect(new_co.start).to eq(Date.new(2025, 1, 3))
    expect(new_co.before).to have_attributes(from: Date.new(2024, 1, 3), to: Date.new(2025, 1, 3), stock: 1.98, index: 1.02)
    expect(new_co.news).to have_attributes(from: Date.new(2024, 12, 20), to: Date.new(2024, 12, 23), stock: 1.1,
                                           index: be_within(1e-9).of(1.02))
  end

  it "counts a period only once it has passed, to the last close on or before its end", :aggregate_failures do
    expect(new_co.after.keys).to eq([1, 6, 12])
    expect(new_co.after[12]).to have_attributes(to: Date.new(2026, 1, 2), stock: 1.0, index: be_within(1e-9).of(110 / 102.0))
    expect(new_co.so_far).to have_attributes(to: Date.new(2026, 2, 27))
  end

  it "sets the members at that close beside it, the one leaving in and the one joining out", :aggregate_failures do
    expect(result.earlier[[Date.new(2024, 1, 3), Date.new(2025, 1, 3)]])
      .to have_attributes(count: 3, rose: 0.0, ahead: 0.0, middle: 1.0)
    expect(result.earlier[[Date.new(2025, 1, 3), Date.new(2026, 1, 2)]])
      .to have_attributes(count: 2, rose: 0.5, ahead: 0.5, middle: be_within(1e-9).of(1.1))
  end

  it "says why a company chosen has no close, and leaves out those the index didn't choose", :aggregate_failures do
    expect(result.additions.map(&:symbol)).to eq(%w[ACQ NEW])
    expect(result.additions.first.missing).to eq("bought")
  end

  it "counts a period that ends on the newest session" do
    Assets::Value.where(asset: Asset.find_by(symbol: "SPY"), date: Date.new(2025, 2, 4)..).delete_all
    expect(new_co.after.keys).to eq([1])
  end

  it "leaves out a period whose last close the stock lacks" do
    Assets::Value.where(asset: Asset.find_by(symbol: "NEW"), date: Date.new(2026, 1, 2)).delete_all
    expect(new_co.after.keys).to eq([1, 6])
  end

  it "has no result without the index's closes" do
    Assets::Value.where(asset: Asset.find_by(symbol: "SPY")).delete_all
    expect(result).to be_nil
  end

  describe described_class::Move do
    it "is ahead only above the index, and leads by the difference", :aggregate_failures do
      expect(described_class.new(from: nil, to: nil, stock: 1.1, index: 1.1)).not_to be_ahead
      expect(described_class.new(from: nil, to: nil, stock: 1.3, index: 1.1).lead).to be_within(1e-9).of(0.2)
    end
  end

  it "draws each month as the stock's lead on the index from that close" do
    expect(new_co.chart.values_at(-12, 0, 12)).to match([be_within(1e-9).of(1.02 / 1.98), 1.0, be_within(1e-9).of(102 / 110.0)])
  end
end
