# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::MarginCloseOutsService do
  subject(:result) { described_class.call(leverages: { "EURUSD=X" => 32, "AUDJPY=X" => 20 }) }

  # At 32:1, half the margin is a move of 1/64, which the drop from 64 to 63 is exactly.
  def seed(symbol, dipping_on: 10, days: 66, from: Date.new(2010, 1, 1))
    dates = (from..(from + 120)).select(&:on_weekday?).first(days)
    seed_asset_values(create(:foreign_exchange, symbol: symbol, name: symbol), dates) { |_, i| { close: i == dipping_on ? 63 : 64 } }
  end

  it "counts the positions, bought and sold, that lost half their margin by each horizon", :aggregate_failures do
    seed("EURUSD=X")

    # Buyers of the sessions before the dip, and the seller of its close.
    expect(result.sole.percents[5]).to be_within(0.001).of(6 * 100.0 / (61 * 2))
    expect(result.sole.percents[20]).to be_within(0.001).of(11 * 100.0 / (46 * 2))
    expect(result.sole.percents[60]).to be_within(0.001).of(50)
  end

  it "counts a loss that comes on the last session of the horizon" do
    seed("EURUSD=X", dipping_on: 60)

    expect(result.sole.percents[60]).to be_within(0.001).of(50)
  end

  it "measures each pair at its own leverage, in the order asked for", :aggregate_failures do
    seed("AUDJPY=X")
    seed("EURUSD=X")

    expect(result.map { |row| [row.symbol, row.leverage] }).to eq([["EURUSD=X", 32], ["AUDJPY=X", 20]])
    expect(result.last.percents.values).to eq([0, 0, 0])
  end

  it "opens no position before 2010" do
    seed("EURUSD=X", dipping_on: 0, days: 66, from: Date.new(2009, 12, 31))

    expect(result.sole.percents.values).to eq([0, 0, 0])
  end

  it "leaves out a pair whose closes start later or are too few", :aggregate_failures do
    seed("EURUSD=X", from: Date.new(2010, 1, 12))
    seed("AUDJPY=X", days: 60)

    expect(result).to be_nil
  end

  it "has no result without the pairs" do
    expect(result).to be_nil
  end
end
