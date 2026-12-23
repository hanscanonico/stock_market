# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::DoublingTimesService do
  subject(:result) { described_class.call(symbol: "^SP500TR") }

  let(:index) { create(:index, symbol: "^SP500TR") }

  # Closes on the first of every month.
  def seed(closes, from: Date.new(2019, 1, 1))
    seed_asset_values(index, closes.each_index.map { |i| from >> i }) { |_date, i| { close: closes[i] } }
  end

  def days(count) = be_within(1e-9).of(count / 365.25)

  it "waits for the first close at twice the level, from every starting month", :aggregate_failures do
    # In days: 120, 28, 61 and 30, then two starts that never double.
    seed([100, 50, 100, 90, 200, 150])

    expect(result.overall).to have_attributes(fastest: days(28), typical: days((61 + 120) / 2.0), slowest: days(120), unfinished: 2)
    expect(result).to have_attributes(first_start: Date.new(2019, 1, 1), as_of: Date.new(2019, 6, 1))
  end

  it "stops at a close inside a month, but starts only from the first one" do
    seed([100, 100, 200])
    seed_asset_values(index, [Date.new(2019, 1, 15)]) { |_date, _i| { close: 200 } }

    expect(result.overall).to have_attributes(fastest: days(14), slowest: days(28), unfinished: 1)
  end

  it "counts each decade of starts apart, without a typical wait until more than half have doubled", :aggregate_failures do
    seed([100, 100, 100, 200, 300], from: Date.new(2019, 10, 1))

    expect(result.decades.keys).to eq([2010, 2020])
    expect(result.decades[2010]).to have_attributes(fastest: days(31), typical: days(61), slowest: days(92), unfinished: 0)
    expect(result.decades[2020].to_h).to eq(fastest: nil, typical: nil, slowest: nil, unfinished: 2)
  end

  it "sets the rule of 72 beside the return since the first start", :aggregate_failures do
    seed([100, *([50] * 22), 100, 121])
    seed_asset_values(index, [Date.new(2018, 12, 20)]) { |_date, _i| { close: 60 } }

    expect(result.yearly_return).to be_within(0.01).of(9.99)
    expect(result.rule_years).to be_within(0.01).of(7.21)
  end

  it "has nothing to show without the index or before more than half of the starts have doubled", :aggregate_failures do
    expect(described_class.call(symbol: "^SP500TR")).to be_nil
    seed([100, 100, 200, 250])
    expect(described_class.call(symbol: "^SP500TR")).to be_nil
  end
end
