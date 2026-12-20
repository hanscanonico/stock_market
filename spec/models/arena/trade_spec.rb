# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Trade do
  it "belongs to a round and an asset" do
    trade = create(:arena_trade)

    expect(trade.round).to be_a(Arena::Round)
    expect(trade.asset).to be_a(Asset)
  end

  it "exposes side predicates" do
    expect(build(:arena_trade, side: "buy")).to be_side_buy
    expect(build(:arena_trade, side: "sell")).to be_side_sell
  end

  it "requires the core ledger fields" do
    trade = described_class.new

    expect(trade).not_to be_valid
    expect(trade.errors.attribute_names).to include(:side, :shares, :price, :fee, :cash_delta, :executed_on)
  end
end
