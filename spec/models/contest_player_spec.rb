# frozen_string_literal: true

require "rails_helper"

RSpec.describe ContestPlayer do
  include ActiveSupport::Testing::TimeHelpers

  let(:contest) { create(:contest, starts_on: Date.new(2027, 1, 4)) }
  let(:stocks) { Array.new(6) { create(:stock, current_price_date: Date.new(2026, 12, 31)) } }

  def player(**attributes) = described_class.new(contest: contest, nickname: "Sam", asset_ids: stocks.first(5).map(&:id), **attributes)

  before { travel_to(Time.zone.local(2027, 1, 2, 12)) }

  it "takes five different US stocks or funds" do
    expect(player).to be_valid
    expect(player(asset_ids: stocks.first(4).map(&:id))).not_to be_valid
    expect(player(asset_ids: [*stocks.first(4), stocks.first].map(&:id))).not_to be_valid
  end

  it "refuses a share priced in another currency, an index or one no longer quoted", :aggregate_failures do
    others = [create(:stock, currency: "EUR", symbol: "MC.PA", current_price_date: Date.new(2026, 12, 31)),
              create(:index, current_price_date: Date.new(2026, 12, 31)),
              create(:stock, current_price_date: Date.new(2026, 11, 2))]
    others.each { expect(player(asset_ids: [*stocks.first(4), it].map(&:id))).not_to be_valid }
  end

  it "refuses a company bought for cash" do
    taken = stocks.last
    stub_const("AssetTakeover::REGISTRY",
               { taken.symbol => AssetTakeover.new(symbol: taken.symbol, closed_on: Date.new(2026, 12, 1), cash_per_share: 10) })
    expect(player(asset_ids: stocks.last(5).map(&:id))).not_to be_valid
  end

  it "takes a nickname as one line of plain text, up to 20 characters", :aggregate_failures do
    expect(player(nickname: "  Zoé\n🐒 ").nickname).to eq("Zoé 🐒")
    expect(player(nickname: "a" * 21)).not_to be_valid
    expect(player(nickname: "see x.com")).not_to be_valid
  end

  it "refuses the names of the lines that always play, in either language" do
    ["The monkey", "le singe", "S&P 500", "Claude Opus"].each do |name|
      expect(player(nickname: name)).not_to be_valid, name
    end
  end

  it "closes the picks at the open of New York on the first day, and leaves the nickname open", :aggregate_failures do
    saved = player.tap(&:save!)
    travel_to(contest.locks_at)
    saved.asset_ids = stocks.last(5).map(&:id)
    expect(saved).not_to be_valid
    expect(saved.errors[:base].first).to include("Picks closed")
    saved.restore_attributes
    saved.nickname = "Samuel"
    expect(saved).to be_valid
  end

  it "is found by its own link only, and not after leaving" do
    saved = player.tap(&:save!)
    expect(described_class.from_token(saved.token)).to eq(saved)
    expect(described_class.from_token(contest.join_token)).to be_nil
    token = saved.token
    saved.destroy!
    expect(described_class.from_token(token)).to be_nil
  end
end
