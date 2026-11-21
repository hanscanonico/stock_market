# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RecentWindowService do
  let(:today) { Date.current }
  let(:asset) { create(:stock, symbol: "AAA") }
  let(:other) { create(:stock, symbol: "BBB") }

  def closes_on(asset, closes_by_days_ago)
    closes_by_days_ago.each do |days_ago, close|
      create(:stock_value, asset: asset, date: today - days_ago, base_price: close)
    end
  end

  def count_queries(&)
    count = 0
    counter = ->(_name, _start, _finish, _id, payload) { count += 1 unless payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    count
  end

  before do
    closes_on(asset, 0 => 13, 2 => 11, 1 => 12, 3 => 10)
    closes_on(other, 0 => 22, 1 => 21)
  end

  it "returns each asset's rows oldest first" do
    window = described_class.call(assets: [asset, other], as_of: today)

    expect(window.transform_values { |values| values.map { |value| value.close.to_i } })
      .to eq(asset => [10, 11, 12, 13], other => [21, 22])
  end

  it "keeps only the newest rows up to the requested count" do
    window = described_class.call(assets: [asset, other], as_of: today, rows: 2)

    expect(window[asset].map(&:date)).to eq([today - 1, today])
  end

  it "never reads a row dated after as_of" do
    window = described_class.call(assets: [asset], as_of: today - 2, rows: 2)

    expect(window[asset].map(&:date)).to eq([today - 3, today - 2])
  end

  it "exposes the date, close and volume the strategies and the brief read" do
    value = described_class.call(assets: [asset], as_of: today)[asset].last
    stored = asset.asset_values.find_by(date: today)

    expect(value).to have_attributes(date: today, close: stored.close, volume: stored.volume)
  end

  it "keeps an asset without rows, with an empty window" do
    empty = create(:stock, symbol: "EMPTY")

    expect(described_class.call(assets: [asset, empty], as_of: today)).to include(empty => [])
  end

  it "loads every window in one query" do
    assets = [asset, other]

    expect(count_queries { described_class.call(assets: assets, as_of: today) }).to eq(1)
  end

  context "with no rows requested" do
    it "returns empty windows without querying" do
      assets = [asset, other]
      window = nil

      expect(count_queries { window = described_class.call(assets: assets, as_of: today, rows: 0) }).to eq(0)
      expect(window).to eq(asset => [], other => [])
    end
  end

  context "with no assets" do
    it "returns an empty hash without querying" do
      expect(count_queries { expect(described_class.call(assets: [], as_of: today)).to eq({}) }).to eq(0)
    end
  end
end
