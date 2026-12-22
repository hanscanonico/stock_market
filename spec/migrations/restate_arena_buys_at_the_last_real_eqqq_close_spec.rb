# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261222200001_restate_arena_buys_at_the_last_real_eqqq_close")

RSpec.describe RestateArenaBuysAtTheLastRealEqqqClose do
  let(:fund) { create(:stock, symbol: "EQQQ.L", currency: "GBP") }
  let(:round) { create(:arena_round) }
  let(:day) { Date.new(2026, 12, 21) }

  def migrate = ActiveRecord::Migration.suppress_messages { described_class.new.up }

  def buy(asset:, price:, on: day)
    trade = create(:arena_trade, round: round, asset: asset, shares: 23.35619508, price: price, fee: 10,
                                 cash_delta: -20_000, executed_on: on)
    position = create(:arena_position, round: round, asset: asset, shares: 23.35619508, entry_price: price,
                                       entry_usd_price: 855.87592209, entry_date: on)
    [trade, position]
  end

  it "buys more shares with the same money at the last real close, once" do
    trade, position = buy(asset: fund, price: 669.5423)

    2.times { migrate }

    expect(trade.reload).to have_attributes(shares: 30.04122673.to_d, price: 520.55, cash_delta: -20_000, fee: 10)
    expect(position.reload).to have_attributes(shares: trade.shares, entry_price: 520.55)
    expect(position.shares * position.entry_usd_price).to be_within(0.01).of(19_990)
  end

  it "leaves a round that has sold since alone" do
    rows = buy(asset: fund, price: 669.5423)
    create(:arena_trade, round: round, asset: fund, side: "sell", shares: 23.35619508, executed_on: day + 1)

    migrate

    expect(rows.map { |row| row.reload.shares }).to all(eq(23.35619508.to_d))
  end

  it "leaves earlier buys and other assets alone" do
    rows = buy(asset: fund, price: 669.5423, on: day - 30) + buy(asset: create(:stock), price: 669.5423)

    migrate

    expect(rows.map { |row| row.reload.shares }).to all(eq(23.35619508.to_d))
  end
end
