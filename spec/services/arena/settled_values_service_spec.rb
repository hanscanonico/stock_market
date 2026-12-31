# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SettledValuesService do
  let(:settled_on) { Date.new(2026, 12, 28) }
  let(:round) do
    create(:arena_round, :settled, started_on: settled_on - 21, ends_on: settled_on - 1, cash_balance: 1_000,
                                   final_value: 101_000)
  end
  let(:stock) { create(:stock, symbol: "HELD") }
  let(:coin) { create(:crypto, symbol: "COIN-USD") }

  before do
    create(:arena_snapshot, round: round, date: settled_on - 1)
    create(:arena_snapshot, round: round, date: settled_on)
    [stock, coin].each do |asset|
      ((settled_on - 9)..settled_on).each { |date| create(:stock_value, asset: asset, date: date, base_price: 100) }
    end
  end

  def hold(asset, shares, value: nil)
    create(:arena_position, round: round, asset: asset, shares: shares, entry_price: 100, entry_usd_price: 100,
                            entry_date: settled_on - 20, settled_usd_value: value)
  end

  def settled_values = round.positions.order(:id).pluck(:settled_usd_value)

  it "values a coin at the price the settling run traded it at, then scales the rest to the settled value" do
    hold(stock, 500)
    hold(coin, 500)
    create(:arena_trade, asset: coin, side: "buy", price: 101, executed_on: settled_on)

    described_class.call(round: round)

    expect(settled_values).to eq([(100_000 * 50_000 / 100_500.to_d).round(2), (100_000 * 50_500 / 100_500.to_d).round(2)])
  end

  it "keeps the exchange rate a holding was bought at, as for one bought before its currency was stored" do
    stock.update!(currency: "EUR")
    hold(stock, 1_000)

    described_class.call(round: round)

    expect(settled_values).to eq([100_000])
  end

  it "leaves the holdings without a value, the stored bars being too far from what settlement saw" do
    hold(stock, 1_100)

    described_class.call(round: round)

    expect(settled_values).to eq([nil])
  end

  it "scales them still at a gap of exactly 1% of the stake" do
    hold(stock, 990)

    described_class.call(round: round)

    expect(settled_values).to eq([100_000])
  end

  it "carries a holding with no close at all at its price of purchase" do
    hold(stock, 500)
    hold(create(:stock, symbol: "NONE"), 500)

    described_class.call(round: round)

    expect(settled_values).to eq([50_000, 50_000])
  end

  it "leaves alone a round whose holdings already have their value" do
    hold(stock, 1_000, value: 99_000)

    described_class.call(round: round)

    expect(settled_values).to eq([99_000])
  end

  it "lists only the settled rounds whose holdings have no value", :aggregate_failures do
    hold(stock, 1_000)
    create(:arena_position, round: create(:arena_round), settled_usd_value: nil)
    create(:arena_position, round: create(:arena_round, :settled), settled_usd_value: 5_000)

    expect(described_class.due).to contain_exactly(round)

    described_class.call(round: round)
    expect(described_class.due).to be_empty
  end
end
