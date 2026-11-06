# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261106000001_move_symbols_to_their_yahoo_successors")

RSpec.describe MoveSymbolsToTheirYahooSuccessors do
  def migrate
    ActiveRecord::Migration.suppress_messages { described_class.new.migrate(:up) }
  end

  def with_bar(asset)
    create(:stock_value, asset: asset, date: Date.current - 1)
    asset
  end

  it "renames an asset Yahoo now quotes under its successor, keeping its bars and references" do
    asset = with_bar(create(:stock, symbol: "BK"))
    watched = create(:watchlist_item, asset: asset)

    migrate

    expect(asset.reload).to have_attributes(symbol: "BNY", asset_values_count: 1)
    expect(asset.asset_values.count).to eq(1)
    expect(watched.reload.asset).to eq(asset)
  end

  it "renames an asset whose stored bars are another series and empties it for a fresh import" do
    asset = with_bar(create(:commodity, symbol: "CU", last_synced_at: 1.day.ago))
    create(:indicator_snapshot, asset: asset)

    migrate

    expect(asset.reload).to have_attributes(symbol: "HG=F", asset_values_count: 0, current_price: nil,
                                            current_price_date: nil, last_synced_at: nil)
    expect(Assets::Value.where(asset_id: asset.id)).to be_empty
    expect(IndicatorSnapshot.where(asset_id: asset.id)).to be_empty
  end

  it "leaves a rename alone once its successor exists" do
    old = create(:stock, symbol: "IAC")
    create(:stock, symbol: "PPLI")

    migrate

    expect(old.reload.symbol).to eq("IAC")
  end

  it "keeps the bars of a successor that already exists" do
    with_bar(create(:commodity, symbol: "CU"))
    successor = with_bar(create(:commodity, symbol: "HG=F"))

    migrate

    expect(successor.reload.asset_values_count).to eq(1)
    expect(successor.asset_values.count).to eq(1)
  end

  it "deletes a junk copy of an instrument configured under its real symbol" do
    with_bar(create(:stock, symbol: "FX"))
    create(:asset_sync_attempt, asset: Asset.find_by!(symbol: "FX"), symbol: "FX")

    migrate

    expect(Asset.find_by(symbol: "FX")).to be_nil
    expect(AssetSyncAttempt.find_by!(symbol: "FX").asset_id).to be_nil
  end

  it "keeps a junk copy a user still watches" do
    asset = create(:stock, symbol: "ORG")
    create(:watchlist_item, asset: asset)

    migrate

    expect(asset.reload.symbol).to eq("ORG")
  end

  it "reclassifies a commodity that is really an equity, keeping its bars and Arena positions" do
    asset = with_bar(create(:commodity, symbol: "SB", name: "Sugar"))
    position = create(:arena_position, asset: asset)
    create(:asset_description, asset: asset)

    migrate

    expect(asset.reload).to have_attributes(category: "stock", name: "Safe Bulkers Inc.", asset_values_count: 1)
    expect(asset.asset_descriptions).to be_empty
    expect(position.reload.asset).to eq(asset)
    expect(Assets::Commodity.count).to eq(0)
  end

  it "reclassifies RB as the ETF it is" do
    asset = create(:commodity, symbol: "RB", name: "RBOB Gasoline")

    migrate

    expect(asset.reload).to have_attributes(category: "etf", name: "ProShares Russell 2000 Dynamic Daily Buffer ETF")
  end

  it "gives Colgate-Palmolive its name back and drops a description written for crude oil" do
    colgate = create(:stock, symbol: "CL", name: "Crude Oil")
    create(:asset_description, asset: colgate)

    migrate

    expect(colgate.reload).to have_attributes(name: "Colgate-Palmolive Company", category: "stock")
    expect(colgate.asset_descriptions).to be_empty
  end
end
