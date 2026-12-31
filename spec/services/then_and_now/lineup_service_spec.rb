# frozen_string_literal: true

require "rails_helper"

RSpec.describe ThenAndNow::LineupService do
  let(:index) { create(:index, symbol: "^IXIC", last_synced_at: Time.current) }
  let(:start) { ThenAndNow::Start }

  def wave(size) = Array.new(size) { |i| (100 + (10 * Math.sin(i / 40.0)) + (i * 0.05)).round(4) }

  def seed(asset, closes, from: Date.new(2000, 1, 3))
    dates = (from..).lazy.select(&:on_weekday?).first(closes.size)
    seed_asset_values(asset, dates) { |_date, i| { open: closes[i], close: closes[i] } }
    dates
  end

  def lineup(newer, older, **)
    described_class.call(newer: newer, older: older, assets: Asset.where(symbol: [newer.symbol, older.symbol]), **)
  end

  describe "the two lines" do
    let!(:dates) { seed(index, wave(3_000)) }

    it "starts a day without a close at the next session", :aggregate_failures do
      saturday = dates[2_000] - 2
      found = lineup(start.on("^IXIC", saturday), start.on("^IXIC", dates[100]))

      expect(saturday).to be_saturday
      expect(found.newer.dates.first).to eq(dates[2_000])
      expect(found.sessions).to eq(999)
    end

    it "sets both lines from their first session and compares them over the sessions of the newer one", :aggregate_failures do
      found = lineup(start.on("^IXIC", dates[2_000]), start.on("^IXIC", dates[100]))
      closes = wave(3_000)

      expect(found.older.dates.first).to eq(dates[100])
      expect(found.compared).to eq(999)
      expect(found.older.changes[999]).to be_within(1e-6).of(((closes[1_099] / closes[100]) - 1) * 100)
      expect(found.likeness).to be_within(1e-9).of(ThenAndNow::Likeness.of(closes[2_000..], closes[100..1_099]))
      expect(found.months).to be_a(ThenAndNow::AlikeMonths::Result).or be_nil
    end

    it "lets the older line go on as long again after the newer one stops", :aggregate_failures do
      expect(lineup(start.on("^IXIC", dates[2_000]), start.on("^IXIC", dates[100])).older.sessions).to eq(1_998)
      expect(lineup(start.on("^IXIC", dates[2_900]), start.on("^IXIC", dates[100])).older.sessions).to eq(99 + 750)
      expect(lineup(start.on("^IXIC", dates[1_500]), start.on("^IXIC", dates[1_000])).older.sessions).to eq(1_999)
    end

    it "counts sessions back from a day, or from the last close", :aggregate_failures do
      found = lineup(start.before("^IXIC", 400), start.before("^IXIC", 400, dates[900]))

      expect(found.newer.dates.first).to eq(dates[2_599])
      expect(found.older.dates.values_at(0, 400)).to eq(dates.values_at(500, 900))
      expect(lineup(start.before("^IXIC", 400), start.before("^IXIC", 400, dates[400])).older.dates.first).to eq(dates[0])
      expect(lineup(start.before("^IXIC", 400), start.before("^IXIC", 400, dates[399]))).to have_attributes(reason: :no_close)
      expect(lineup(start.before("^IXIC", 400), start.before("^IXIC", 4, dates[0] - 1))).to have_attributes(reason: :no_close)
    end

    it "says where a line doesn't move" do
      flat = seed(create(:index, symbol: "^FCHI", last_synced_at: Time.current), [50.0] * 500)

      expect(lineup(start.on("^IXIC", dates[2_600]), start.on("^FCHI", flat.first))).to have_attributes(likeness: nil, without_likeness: :flat)
    end

    it "works out no likeness over too few sessions, or over stretches that share sessions", :aggregate_failures do
      expect(lineup(start.on("^IXIC", dates[2_800]), start.on("^IXIC", dates[100]))).to have_attributes(likeness: nil, without_likeness: :short)
      expect(lineup(start.on("^IXIC", dates[2_749]), start.on("^IXIC", dates[100])).without_likeness).to be_nil
      expect(lineup(start.on("^IXIC", dates[2_000]), start.on("^IXIC", dates[1_500]))).to have_attributes(likeness: nil, without_likeness: :shared)
      expect(lineup(start.on("^IXIC", dates[2_000]), start.on("^IXIC", dates[1_000])).without_likeness).to be_nil
      expect(lineup(start.on("^IXIC", dates[2_000]), start.on("^IXIC", dates[1_001])).without_likeness).to eq(:shared)
    end

    it "refuses what it can't lay over each other", :aggregate_failures do
      expect(lineup(start.on("^IXIC", dates[0] - 30), start.on("^IXIC", dates[5]))).to have_attributes(reason: :before_first, date: dates[0])
      expect(lineup(start.on("^IXIC", dates.last + 1), start.on("^IXIC", dates[5]))).to have_attributes(reason: :after_last, date: dates.last)
      expect(lineup(start.on("^IXIC", dates[10] - 1), start.on("^IXIC", dates[10] - 2))).to have_attributes(reason: :same, date: dates[10])
      expect(lineup(start.on("^IXIC", dates[-20]), start.on("^IXIC", dates[5]))).to have_attributes(reason: :too_short, date: dates[-20])
      expect(lineup(start.on("^IXIC", dates[-21]), start.on("^IXIC", dates[5]))).not_to be_refused
    end

    it "refuses an asset without closes" do
      create(:index, symbol: "^FCHI")

      expect(lineup(start.on("^FCHI", dates[100]), start.on("^IXIC", dates[5]))).to have_attributes(reason: :no_closes, date: nil)
    end
  end

  it "gives no likeness beyond the longest stretch it compares", :aggregate_failures do
    dates = seed(index, wave(5_100))

    expect(lineup(start.on("^IXIC", dates[5_099 - 2_521]), start.on("^IXIC", dates[0])).without_likeness).to eq(:long)
    expect(lineup(start.on("^IXIC", dates[5_099 - 2_520]), start.on("^IXIC", dates[0])).without_likeness).to be_nil
  end

  it "takes the line of another asset, and looks for months as alike in the newer one", :aggregate_failures do
    cisco = seed(create(:stock, symbol: "CSCO", last_synced_at: Time.current), wave(1_500), from: Date.new(1995, 8, 9))
    seed(create(:stock, symbol: "NVDA", last_synced_at: Time.current), wave(2_500).map { it * 2 }, from: Date.new(2007, 1, 1))
    allow(ThenAndNow::AlikeMonths).to receive(:of).and_call_original

    found = lineup(start.on("NVDA", Date.new(2007, 1, 1)), start.on("CSCO", cisco.first))

    expect([found.newer.symbol, found.older.symbol, found.compared]).to eq(["NVDA", "CSCO", 1_499])
    expect(found.likeness).to be_within(1e-9).of(1)
    expect(ThenAndNow::AlikeMonths).to have_received(:of).with(hash_including(year: 252, excluded: nil))
  end

  it "stops a line at a hole in the history", :aggregate_failures do
    dates = seed(index, wave(600))
    seed(index, wave(400), from: dates.last + 60)

    expect(lineup(start.on("^IXIC", dates[300]), start.on("^IXIC", dates[0])).newer.dates.last).to eq(dates.last)
    expect(lineup(start.on("^IXIC", dates.last + 30), start.on("^IXIC", dates[0]))).to have_attributes(reason: :no_close)
  end

  it "takes a close up to ten days after the day asked", :aggregate_failures do
    dates = seed(index, wave(600))
    later = seed(index, wave(300), from: dates.last + 20)

    expect(lineup(start.on("^IXIC", later.first - 10), start.on("^IXIC", dates[0])).newer.dates.first).to eq(later.first)
    expect(lineup(start.on("^IXIC", later.first - 11), start.on("^IXIC", dates[0]))).to have_attributes(reason: :no_close)
  end

  it "starts a line on the first close after a hole, and stops it at the next one", :aggregate_failures do
    dates = seed(index, wave(600))
    after = seed(index, wave(300), from: dates.last + 60)
    third = seed(index, wave(200), from: after.last + 60)
    seed(index, wave(300), from: third.last + 60)

    expect(lineup(start.on("^IXIC", after.first), start.on("^IXIC", dates[0])).newer.dates.last).to eq(after.last)
    expect(lineup(start.on("^IXIC", third.first), start.on("^IXIC", dates[0])).newer.dates.last).to eq(third.last)
  end

  it "stops the older line at a hole in its own asset's history" do
    cisco = create(:stock, symbol: "CSCO", last_synced_at: Time.current)
    cisco_dates = seed(cisco, wave(300), from: Date.new(1995, 8, 9))
    seed(cisco, wave(300), from: cisco_dates.last + 60)
    seed(create(:stock, symbol: "NVDA", last_synced_at: Time.current), wave(800), from: Date.new(2007, 1, 1))

    expect(lineup(start.on("NVDA", Date.new(2007, 1, 1)), start.on("CSCO", cisco_dates.first)).older.dates.last).to eq(cisco_dates.last)
  end

  it "counts a year of a coin as 365 sessions" do
    coin = create(:crypto, symbol: "BTC-USD", last_synced_at: Time.current)
    dates = (Date.new(2015, 1, 1)..).first(2_000)
    seed_asset_values(coin, dates) { |_date, i| { open: wave(2_000)[i], close: wave(2_000)[i] } }
    allow(ThenAndNow::AlikeMonths).to receive(:of).and_call_original

    lineup(start.on("BTC-USD", dates[1_500]), start.on("BTC-USD", dates[20]))

    expect(ThenAndNow::AlikeMonths).to have_received(:of).with(hash_including(year: 365))
  end

  it "keeps a ready pair until the next sync" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    dates = seed(index, wave(1_200))
    pair = [start.on("^IXIC", dates[900]), start.on("^IXIC", dates[0])]
    first = lineup(*pair, cache_as: "ready")

    again = nil

    expect(count_queries { again = lineup(*pair, cache_as: "ready") }).to be <= 1
    expect(again).to eq(first)
  end

  it "works out a visitor's pair afresh each time", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    dates = seed(index, wave(1_200))
    pair = [start.on("^IXIC", dates[900]), start.on("^IXIC", dates[0])]
    lineup(*pair)

    expect(count_queries { lineup(*pair) }).to be >= 2
    expect(Rails.cache.instance_variable_get(:@data)).to be_empty
  end
end
