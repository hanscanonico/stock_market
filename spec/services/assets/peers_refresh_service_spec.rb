# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::PeersRefreshService do
  include ActiveSupport::Testing::TimeHelpers

  let(:days) { (Date.new(2026, 1, 1)..Date.new(2026, 12, 23)).select(&:on_weekday?) }

  before { travel_to Time.utc(2026, 12, 27, 8) }

  # +own+ is the part of its moves that it shares with nobody.
  def priced(type, symbol, own:, seed:, on: days)
    shared = Random.new(1)
    alone = Random.new(seed)
    close = 100.0
    closes = days.index_with { close *= 1 + (((1 - own) * shared.rand(-0.03..0.03)) + (own * alone.rand(-0.03..0.03))) }
    create(type, symbol: symbol, current_price: 100, current_price_date: on.last).tap do |asset|
      seed_asset_values(asset, on) { |date| { close: closes[date] } }
    end
  end

  def peers_of(symbol) = Asset.find_by_symbol(symbol).asset_peers.closest_first.map { |found| [found.peer.symbol, found.correlation.round(1)] }

  it "keeps, closest first, those of its kind that moved like it", :aggregate_failures do
    priced(:stock, "JPM", own: 0, seed: 2)
    priced(:stock, "BAC", own: 0.2, seed: 3)
    priced(:stock, "WFC", own: 0.4, seed: 4)
    priced(:stock, "KDP", own: 1, seed: 5)
    priced(:etf, "XLF", own: 0, seed: 6)

    expect(described_class.call).to eq(3)
    expect(peers_of("JPM").map(&:first)).to eq(%w[BAC WFC])
    expect(peers_of("JPM").map(&:last)).to match([be >= 0.9, be_between(0.7, 0.9)])
    expect(peers_of("BAC").map(&:first)).to eq(%w[JPM WFC])
    expect(peers_of("KDP")).to be_empty
    expect(peers_of("XLF")).to be_empty
  end

  it "replaces those of the week before, and leaves out a stock without recent prices", :aggregate_failures do
    jpm = priced(:stock, "JPM", own: 0, seed: 2)
    AssetPeer.create!(asset: jpm, peer: priced(:stock, "KDP", own: 1, seed: 5), correlation: 0.6, since: days.first)
    priced(:stock, "BAC", own: 0.2, seed: 3)
    priced(:stock, "WFC", own: 0.1, seed: 4, on: days.first(200))

    described_class.call
    expect(peers_of("JPM").map(&:first)).to eq(%w[BAC])
  end

  it "keeps the day from which it compares them" do
    priced(:stock, "JPM", own: 0, seed: 2)
    priced(:stock, "BAC", own: 0, seed: 3)
    priced(:stock, "SPCX", own: 0.1, seed: 4, on: days.last(125))

    described_class.call
    since = AssetPeer.all.to_h { |found| [[found.asset.symbol, found.peer.symbol], found.since] }
    expect(since).to eq(%w[JPM BAC] => days.first, %w[BAC JPM] => days.first, %w[JPM SPCX] => days[-125], %w[SPCX JPM] => days[-125],
                        %w[BAC SPCX] => days[-125], %w[SPCX BAC] => days[-125])
  end

  it "leaves out those we no longer follow, and empties the list if nothing moves alike", :aggregate_failures do
    jpm = priced(:stock, "JPM", own: 0, seed: 2)
    AssetPeer.create!(asset: jpm, peer: priced(:stock, "BAC", own: 0, seed: 3).tap { |bac| bac.update_columns(symbol: "GONE") }, correlation: 0.6, since: days.first)

    expect(described_class.call).to eq(0)
    expect(AssetPeer.count).to eq(0)
  end

  it "keeps the eight closest" do
    %w[JPM BAC WFC C GS MS USB PNC TFC AXP].each_with_index { |symbol, i| priced(:stock, symbol, own: 0.03 * i, seed: i) }

    described_class.call
    expect(peers_of("JPM").map(&:first)).to eq(%w[BAC WFC C GS MS USB PNC TFC])
  end

  it "looks back a year" do
    before = (Date.new(2025, 6, 2)..Date.new(2025, 12, 26)).select(&:on_weekday?)
    { "JPM" => [50, 100], "BAC" => [100, 50] }.each do |symbol, opposite|
      seed_asset_values(priced(:stock, symbol, own: 0, seed: 2), before) { |_, i| { close: opposite[i % 2] } }
    end

    described_class.call
    expect(peers_of("JPM")).to eq([["BAC", 1.0]])
  end
end
